import Foundation

/// Startargument för demo/skärmbilder:
///   -demo              visa exempeldata (sparas inte)
///   -tab N             starta på flik N (0–3)
///   -autoplay          bläddra automatiskt (flikar, eller månader i kalendern)
///   -calendar          öppna kalendern direkt (på fliken Plan)
///   -day 2026-11-03    vald dag i kalendern
enum DemoMode {
    private static let args = ProcessInfo.processInfo.arguments
    static var isOn: Bool { args.contains("-demo") }
    static var autoplay: Bool { args.contains("-autoplay") }
    static var openCalendar: Bool { args.contains("-calendar") }
    static var openSettings: Bool { args.contains("-settings") }

    static var initialTab: Int {
        if openCalendar { return 1 }
        guard let i = args.firstIndex(of: "-tab"), i + 1 < args.count, let n = Int(args[i + 1]) else { return 0 }
        return n
    }

    static var selectedDay: Date? {
        guard let i = args.firstIndex(of: "-day"), i + 1 < args.count else { return nil }
        let parts = args[i + 1].split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return DayMath.date(parts[0], parts[1], parts[2])
    }
}
