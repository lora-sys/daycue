import AppKit
import DayCueDomain
import DayCueScheduler

final class LockedFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var locked = false

    func set(_ value: Bool) {
        lock.lock()
        locked = value
        lock.unlock()
    }

    func get() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return locked
    }
}

@MainActor
final class ScreenState {
    private let flag: LockedFlag
    private var screenLocked = false
    private var screensaverActive = false
    private var sleeping = false
    private var sessionResigned = false
    private var observerTokens: [NSObjectProtocol] = []
    private var started = false

    var onResume: ((ReconcileReason) -> Void)?

    init(flag: LockedFlag) {
        self.flag = flag
    }

    var isLocked: Bool {
        screenLocked || screensaverActive || sleeping || sessionResigned
    }

    func start() {
        guard !started else { return }
        started = true
        let distributed = DistributedNotificationCenter.default()
        observerTokens.append(contentsOf: [
            distributed.addObserver(forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
                _Concurrency.Task { @MainActor in self?.handleLock() }
            },
            distributed.addObserver(forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
                _Concurrency.Task { @MainActor in self?.handleUnlock() }
            },
            distributed.addObserver(forName: Notification.Name("com.apple.screensaver.didstart"), object: nil, queue: .main) { [weak self] _ in
                _Concurrency.Task { @MainActor in self?.handleScreensaver(started: true) }
            },
            distributed.addObserver(forName: Notification.Name("com.apple.screensaver.didstop"), object: nil, queue: .main) { [weak self] _ in
                _Concurrency.Task { @MainActor in self?.handleScreensaver(started: false) }
            },
        ])

        let workspace = NSWorkspace.shared.notificationCenter
        observerTokens.append(contentsOf: [
            workspace.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
                _Concurrency.Task { @MainActor in self?.handleSleep() }
            },
            workspace.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                _Concurrency.Task { @MainActor in self?.handleWake() }
            },
            workspace.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
                _Concurrency.Task { @MainActor in self?.onResume?(.wake) }
            },
            workspace.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
                _Concurrency.Task { @MainActor in self?.handleSession(resigned: true) }
            },
            workspace.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
                _Concurrency.Task { @MainActor in self?.handleSession(resigned: false) }
            },
        ])
        updateFlag()
    }

    private func handleLock() {
        screenLocked = true
        updateFlag()
    }

    private func handleUnlock() {
        screenLocked = false
        updateFlag()
        onResume?(.unlock)
    }

    private func handleScreensaver(started: Bool) {
        screensaverActive = started
        updateFlag()
        if !started {
            onResume?(.unlock)
        }
    }

    private func handleSleep() {
        sleeping = true
        updateFlag()
    }

    private func handleWake() {
        sleeping = false
        updateFlag()
        onResume?(.wake)
    }

    private func handleSession(resigned: Bool) {
        sessionResigned = resigned
        updateFlag()
        if !resigned {
            onResume?(.unlock)
        }
    }

    private func updateFlag() {
        flag.set(isLocked)
    }
}

enum StatusIcon {
    static func image(paused: Bool) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            NSColor.black.setStroke()
            NSColor.black.setFill()
            let path = NSBezierPath()
            path.lineWidth = 1.6
            path.lineCapStyle = .round
            path.lineJoinStyle = .round

            path.move(to: NSPoint(x: 4.6, y: 14.6))
            path.line(to: NSPoint(x: 13.4, y: 14.6))
            path.move(to: NSPoint(x: 4.6, y: 3.4))
            path.line(to: NSPoint(x: 13.4, y: 3.4))

            path.move(to: NSPoint(x: 5.8, y: 14.6))
            path.curve(
                to: NSPoint(x: 9, y: 9),
                controlPoint1: NSPoint(x: 5.9, y: 12),
                controlPoint2: NSPoint(x: 6.8, y: 9.8)
            )
            path.curve(
                to: NSPoint(x: 5.8, y: 3.4),
                controlPoint1: NSPoint(x: 6.8, y: 8.2),
                controlPoint2: NSPoint(x: 5.9, y: 6)
            )
            path.move(to: NSPoint(x: 12.2, y: 14.6))
            path.curve(
                to: NSPoint(x: 9, y: 9),
                controlPoint1: NSPoint(x: 12.1, y: 12),
                controlPoint2: NSPoint(x: 11.2, y: 9.8)
            )
            path.curve(
                to: NSPoint(x: 12.2, y: 3.4),
                controlPoint1: NSPoint(x: 11.2, y: 8.2),
                controlPoint2: NSPoint(x: 12.1, y: 6)
            )
            path.stroke()

            let sand = NSBezierPath()
            sand.move(to: NSPoint(x: 7.4, y: 5.2))
            sand.line(to: NSPoint(x: 10.6, y: 5.2))
            sand.line(to: NSPoint(x: 9, y: 6.9))
            sand.close()
            sand.fill()

            if paused {
                let slash = NSBezierPath()
                slash.lineWidth = 1.8
                slash.lineCapStyle = .round
                slash.move(to: NSPoint(x: 3.2, y: 15.4))
                slash.line(to: NSPoint(x: 14.8, y: 2.6))
                slash.stroke()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = paused ? "DayCue 日序（提醒已暂停）" : "DayCue 日序"
        return image
    }
}

enum AppLog {
    static func write(_ message: String) {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        let line = "[\(formatter.string(from: Date()))] \(message)\n"
        if let data = line.data(using: .utf8) {
            FileHandle.standardError.write(data)
        }
    }
}
