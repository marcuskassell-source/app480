import Foundation

extension Locale {
    static let sv = Locale(identifier: "sv_SE")
}

extension Date {
    /// "2 november"
    var dayMonth: String { formatted(.dateTime.day().month(.wide).locale(.sv)) }
    /// "2 nov."
    var shortDayMonth: String { formatted(.dateTime.day().month(.abbreviated).locale(.sv)) }
    /// "2 nov. 2026"
    var dayMonthYear: String { formatted(.dateTime.day().month(.abbreviated).year().locale(.sv)) }
    /// "maj 2030"
    var monthYear: String { formatted(.dateTime.month(.wide).year().locale(.sv)) }
}

extension Double {
    var kr: String {
        formatted(.currency(code: "SEK").precision(.fractionLength(0)).locale(.sv))
    }
}
