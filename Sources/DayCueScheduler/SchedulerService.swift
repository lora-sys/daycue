import DayCueDomain
import Foundation

public actor SchedulerService {
    private let planRepository: any PlanRepository
    private let eventLog: any EventLogStore
    private let settingsStore: any SettingsStore
    private let presenter: any PromptPresenting
    private let now: @Sendable () -> Date
    private let calendar: @Sendable () -> Calendar
    private let isLocked: @Sendable () -> Bool
    private let notificationsAuthorized: @Sendable () async -> Bool
    private let autoSchedule: Bool

    private var eventTimer: _Concurrency.Task<Void, Never>?
    private var midnightTimer: _Concurrency.Task<Void, Never>?
    private var retryTimer: _Concurrency.Task<Void, Never>?
    private var heartbeatTask: _Concurrency.Task<Void, Never>?
    private var started = false
    private var reconcileGeneration = 0

    public init(
        planRepository: any PlanRepository,
        eventLog: any EventLogStore,
        settingsStore: any SettingsStore,
        presenter: any PromptPresenting,
        now: @escaping @Sendable () -> Date = { Date() },
        calendar: @escaping @Sendable () -> Calendar = { DayClock.defaultCalendar() },
        isLocked: @escaping @Sendable () -> Bool = { false },
        notificationsAuthorized: @escaping @Sendable () async -> Bool = { false },
        autoSchedule: Bool = true
    ) {
        self.planRepository = planRepository
        self.eventLog = eventLog
        self.settingsStore = settingsStore
        self.presenter = presenter
        self.now = now
        self.calendar = calendar
        self.isLocked = isLocked
        self.notificationsAuthorized = notificationsAuthorized
        self.autoSchedule = autoSchedule
    }

    public func start() async {
        guard !started else { return }
        started = true
        if autoSchedule {
            startHeartbeat()
        }
        await reconcile(reason: .launch)
    }

    public func stop() {
        started = false
        eventTimer?.cancel()
        midnightTimer?.cancel()
        retryTimer?.cancel()
        heartbeatTask?.cancel()
        eventTimer = nil
        midnightTimer = nil
        retryTimer = nil
        heartbeatTask = nil
    }

    public func reconcile(reason: ReconcileReason) async {
        reconcileGeneration += 1
        let generation = reconcileGeneration
        retryTimer?.cancel()
        retryTimer = nil

        let currentNow = now()
        let clock = DayClock(calendar: calendar())
        let todayKey = clock.dateKey(for: currentNow)

        let outcome: PlanLoadOutcome
        do {
            outcome = try planRepository.loadPlan(for: todayKey)
        } catch {
            scheduleRetry(generation: generation)
            return
        }

        let recorded: [EventRecord]
        do {
            recorded = try eventLog.records(for: todayKey)
        } catch {
            scheduleRetry(generation: generation)
            return
        }

        let settings = settingsStore.loadSettings()
        let locked = isLocked()
        let authorized = await notificationsAuthorized()
        guard generation == reconcileGeneration else { return }

        let input = ReconcileInput(
            now: currentNow,
            reason: reason,
            plan: outcome.plan,
            recorded: recorded,
            settings: settings,
            isLocked: locked,
            notificationAuthorized: authorized,
            clock: clock
        )
        let output = SchedulerEngine.reconcile(input)

        if !output.records.isEmpty {
            do {
                try eventLog.append(output.records, for: todayKey)
            } catch {
                scheduleRetry(generation: generation)
                return
            }
        }
        guard generation == reconcileGeneration else { return }

        for action in output.actions {
            await present(action)
            if generation != reconcileGeneration {
                return
            }
        }

        scheduleTimers(nextFireDate: output.nextFireDate, nextMidnight: output.nextMidnight, now: currentNow)
    }

    public func pendingFutureEventCount() -> Int {
        let currentNow = now()
        let clock = DayClock(calendar: calendar())
        let todayKey = clock.dateKey(for: currentNow)
        let settings = settingsStore.loadSettings()
        guard !settings.remindersPaused else { return 0 }
        guard let outcome = try? planRepository.loadPlan(for: todayKey),
              let plan = outcome.plan else {
            return 0
        }
        guard let recorded = try? eventLog.records(for: todayKey) else {
            return 0
        }
        let keys = Set(recorded.map(\.key))
        let events = EventDerivation.events(for: plan, clock: clock)
        return events.filter { !keys.contains($0.key) && $0.scheduledAt > currentNow }.count
    }

    @MainActor
    private func present(_ action: SchedulerAction) {
        switch action {
        case .start(let prompt, let followedBy):
            presenter.presentStart(prompt, followedByStatus: followedBy)
        case .prewrap(let prompt):
            presenter.presentPrewrap(prompt)
        case .status(let prompt):
            presenter.presentStatus(prompt)
        case .resume(let prompt):
            presenter.presentResumeCard(prompt)
        case .lockedNotification(let request):
            presenter.presentLockedNotification(request)
        }
    }

    private func scheduleRetry(generation: Int) {
        guard autoSchedule else { return }
        retryTimer?.cancel()
        retryTimer = _Concurrency.Task { [weak self] in
            do {
                try await _Concurrency.Task.sleep(nanoseconds: UInt64(Timing.retryDelay * 1_000_000_000))
            } catch {
                return
            }
            guard !_Concurrency.Task.isCancelled else { return }
            await self?.reconcile(reason: .timer)
        }
    }

    private func scheduleTimers(nextFireDate: Date?, nextMidnight: Date?, now currentNow: Date) {
        guard autoSchedule else { return }
        eventTimer?.cancel()
        eventTimer = nil
        midnightTimer?.cancel()
        midnightTimer = nil

        if let nextFireDate {
            let delay = max(0, nextFireDate.timeIntervalSince(currentNow))
            eventTimer = makeTimerTask(delay: delay, reason: .timer)
        }
        if let nextMidnight {
            let delay = max(0, nextMidnight.timeIntervalSince(currentNow))
            midnightTimer = makeTimerTask(delay: delay, reason: .dayChange)
        }
    }

    private func makeTimerTask(delay: TimeInterval, reason: ReconcileReason) -> _Concurrency.Task<Void, Never> {
        _Concurrency.Task { [weak self] in
            let nanoseconds = UInt64(min(max(delay, 0), 86_400) * 1_000_000_000)
            do {
                try await _Concurrency.Task.sleep(nanoseconds: nanoseconds)
            } catch {
                return
            }
            guard !_Concurrency.Task.isCancelled else { return }
            await self?.reconcile(reason: reason)
        }
    }

    private func startHeartbeat() {
        heartbeatTask?.cancel()
        heartbeatTask = _Concurrency.Task { [weak self] in
            while !_Concurrency.Task.isCancelled {
                do {
                    try await _Concurrency.Task.sleep(nanoseconds: UInt64(Timing.heartbeatInterval * 1_000_000_000))
                } catch {
                    break
                }
                guard !_Concurrency.Task.isCancelled else { break }
                await self?.reconcile(reason: .heartbeat)
            }
        }
    }
}
