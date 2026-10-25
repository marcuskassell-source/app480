import Foundation
import UserNotifications

enum Notifications {
    static func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    /// Lägger om alla påminnelser utifrån den aktiva planen.
    static func reschedule(_ h: Household) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        let now = Date()

        for p in h.activePlan.periods where p.start > now {
            let name = p.isDoubleDays ? "Er" : "\(h.parent(p.parent).name)s"
            if !p.appliedAtFK {
                let remind = DayMath.addDays(-14, to: p.start)
                if remind > now {
                    add(id: "apply-\(p.id)",
                        title: "Dags att ansöka hos FK",
                        body: "\(name) ledighet börjar \(p.start.dayMonth). Ansök om föräldrapenning i god tid.",
                        at: remind)
                }
            }
            let dayBefore = DayMath.addDays(-1, to: p.start)
            if dayBefore > now {
                add(id: "start-\(p.id)",
                    title: "Ledigheten börjar i morgon",
                    body: "\(name) period: \(DayMath.days(p)) dagar, \(p.daysPerWeek) dagar/vecka.",
                    at: dayBefore)
            }
        }

        let summary = Calculator.summary(h)
        if summary.mustUseBeforeFour > 0,
           let remind = DayMath.cal.date(byAdding: .month, value: -6, to: summary.fourYearDate),
           remind > now {
            add(id: "four-year",
                title: "4-årsdagen närmar sig",
                body: "\(summary.mustUseBeforeFour) dagar behöver tas ut före \(summary.fourYearDate.dayMonthYear).",
                at: remind)
        }
    }

    private static func add(id: String, title: String, body: String, at date: Date) {
        var comps = DayMath.cal.dateComponents([.year, .month, .day], from: date)
        comps.hour = 9
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
