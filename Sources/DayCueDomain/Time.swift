import Foundation

public enum TimeText {
    public static func format(minute: Int) -> String {
        let clamped = max(0, minute)
        return String(format: "%02d:%02d", clamped / 60, clamped % 60)
    }

    public static func parse(_ raw: String) -> Int? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        let hourPart = String(parts[0])
        let minutePart = String(parts[1])
        guard (1...2).contains(hourPart.count), minutePart.count == 2 else { return nil }
        guard hourPart.allSatisfy(\.isNumber), minutePart.allSatisfy(\.isNumber) else { return nil }
        guard let hour = Int(hourPart), let minute = Int(minutePart) else { return nil }
        guard hour >= 0, hour <= 24, minute >= 0, minute <= 59 else { return nil }
        let total = hour * 60 + minute
        guard total <= 1440 else { return nil }
        return total
    }
}

public struct DayClock: Sendable {
    public var calendar: Calendar

    public init(calendar: Calendar = DayClock.defaultCalendar()) {
        self.calendar = calendar
    }

    public static func defaultCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        calendar.locale = Locale(identifier: "zh_CN")
        return calendar
    }

    public static func fixed(calendar: Calendar = DayClock.defaultCalendar(), now: Date) -> DayClock {
        var copy = calendar
        copy.timeZone = calendar.timeZone
        _ = now
        return DayClock(calendar: copy)
    }

    public func dateKey(for date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    public func startOfDay(forKey key: String) -> Date? {
        let pieces = key.split(separator: "-", omittingEmptySubsequences: false)
        guard pieces.count == 3,
              pieces[0].count == 4, pieces[1].count == 2, pieces[2].count == 2,
              pieces.allSatisfy({ $0.allSatisfy({ $0.isASCII && $0.isNumber }) }),
              let year = Int(pieces[0]),
              let month = Int(pieces[1]),
              let day = Int(pieces[2]) else {
            return nil
        }
        var components = DateComponents()
        components.calendar = calendar
        components.timeZone = calendar.timeZone
        components.year = year
        components.month = month
        components.day = day
        components.hour = 0
        components.minute = 0
        components.second = 0
        guard let date = calendar.date(from: components) else { return nil }
        let check = calendar.dateComponents([.year, .month, .day], from: date)
        guard check.year == year, check.month == month, check.day == day else { return nil }
        return date
    }

    public func isValidDateKey(_ key: String) -> Bool {
        startOfDay(forKey: key) != nil
    }

    public func date(forMinute minute: Int, onDateKey key: String) -> Date? {
        guard let dayStart = startOfDay(forKey: key) else { return nil }
        if minute >= 1440 {
            guard let next = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return nil }
            return next.addingTimeInterval(TimeInterval(minute - 1440) * 60)
        }
        guard minute >= 0 else { return nil }
        let components = DateComponents(hour: minute / 60, minute: minute % 60, second: 0)
        guard let matched = calendar.nextDate(
            after: dayStart.addingTimeInterval(-1),
            matching: components,
            matchingPolicy: .nextTime,
            repeatedTimePolicy: .first,
            direction: .forward
        ) else {
            return dayStart.addingTimeInterval(TimeInterval(minute) * 60)
        }
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86400)
        if matched >= endOfDay {
            return dayStart.addingTimeInterval(TimeInterval(minute) * 60)
        }
        return matched
    }

    public func minuteOfDay(for date: Date) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    public func nextMidnight(after date: Date) -> Date? {
        let start = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .day, value: 1, to: start)
    }

    public func weekdayIndex(forKey key: String) -> Int? {
        guard let start = startOfDay(forKey: key) else { return nil }
        return calendar.component(.weekday, from: start)
    }

    public func dayNumber(forKey key: String) -> Date? {
        startOfDay(forKey: key)
    }
}

public enum DateDisplay {
    private static let weekdays = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]

    public static func shortDate(forKey key: String, clock: DayClock = DayClock()) -> String {
        let pieces = key.split(separator: "-")
        guard pieces.count == 3, let month = Int(pieces[1]), let day = Int(pieces[2]) else {
            return key
        }
        let weekday = clock.weekdayIndex(forKey: key) ?? 1
        let index = max(0, min(6, weekday - 1))
        return "\(month)月\(day)日 \(weekdays[index])"
    }
}
