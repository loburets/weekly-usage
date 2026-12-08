import Foundation

struct UsageWindow: Decodable, Sendable {
    let usedPercent: Double
    let windowDurationMins: Int?
    let resetsAt: Double?

    var used: Double { min(100, max(0, usedPercent)) }
}

struct RateLimits: Decodable, Sendable {
    let primary: UsageWindow?
    let secondary: UsageWindow?
}

struct LimitReport: Decodable, Sendable {
    let rateLimits: RateLimits
    let rateLimitsByLimitId: [String: RateLimits]?

    var weekly: UsageWindow? {
        let limits = rateLimitsByLimitId?["codex"] ?? rateLimits
        return [limits.primary, limits.secondary].compactMap { $0 }
            .first { $0.windowDurationMins == 7 * 24 * 60 }
    }
}

struct DailyUsage: Decodable, Sendable {
    let startDate: String
    let tokens: Int
}

struct UsageReport: Decodable, Sendable {
    let dailyUsageBuckets: [DailyUsage]?
}

struct WeeklyBudget {
    let used: Double
    let planned: Double?
    let reset: Date?
    var daysLeft: Double { (100 - used) / 20 }

    init(window: UsageWindow, now: Date, calendar: Calendar = .current) {
        used = window.used
        reset = window.resetsAt.map { Date(timeIntervalSince1970: $0) }
        guard let reset, reset > now, let minutes = window.windowDurationMins else {
            planned = nil
            return
        }

        let start = reset.addingTimeInterval(-Double(minutes) * 60)
        let total = Self.workdays(from: start, to: reset, calendar: calendar)
        let elapsed = Self.workdays(from: start, to: max(start, now), calendar: calendar)
        planned = total > 0 ? min(100, 100 * elapsed / total) : nil
    }

    private static func workdays(from start: Date, to end: Date, calendar: Calendar) -> Double {
        var cursor = start
        var days = 0.0
        while cursor < end, let day = calendar.dateInterval(of: .day, for: cursor) {
            let weekday = calendar.component(.weekday, from: cursor)
            if (2...6).contains(weekday) {
                days += min(day.end, end).timeIntervalSince(cursor) / day.duration
            }
            cursor = day.end
        }
        return days
    }
}
