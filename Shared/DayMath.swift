import Foundation

enum DayMath {
    static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "sv_SE")
        c.timeZone = .current
        c.firstWeekday = 2
        return c
    }()

    static func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d))!
    }

    static func addDays(_ n: Int, to date: Date) -> Date {
        cal.date(byAdding: .day, value: n, to: cal.startOfDay(for: date))!
    }

    /// 0 = måndag … 6 = söndag
    static func weekdayIndex(_ date: Date) -> Int {
        (cal.component(.weekday, from: date) + 5) % 7
    }

    static func isWeekday(_ date: Date) -> Bool { weekdayIndex(date) < 5 }

    static func isLeaveDay(_ date: Date, daysPerWeek: Int) -> Bool {
        weekdayIndex(date) < daysPerWeek
    }

    static func covers(_ p: LeavePeriod, _ day: Date) -> Bool {
        let d = cal.startOfDay(for: day)
        return cal.startOfDay(for: p.start) <= d && d <= cal.startOfDay(for: p.end)
    }

    /// Antal ledighetsdagar i perioden inom [from, to], båda inklusive.
    static func days(_ p: LeavePeriod, from: Date? = nil, to: Date? = nil) -> Int {
        var d = cal.startOfDay(for: p.start)
        if let from { d = max(d, cal.startOfDay(for: from)) }
        var last = cal.startOfDay(for: p.end)
        if let to { last = min(last, cal.startOfDay(for: to)) }
        var n = 0
        while d <= last {
            if isLeaveDay(d, daysPerWeek: p.daysPerWeek) { n += 1 }
            d = cal.date(byAdding: .day, value: 1, to: d)!
        }
        return n
    }

    static func monthStart(_ date: Date) -> Date {
        cal.dateInterval(of: .month, for: date)!.start
    }

    static func monthLastDay(_ date: Date) -> Date {
        cal.date(byAdding: .day, value: -1, to: cal.dateInterval(of: .month, for: date)!.end)!
    }
}
