import Foundation

/// Regler och belopp för föräldrapenning.
/// Belopp gäller 2026 – kontrollera mot forsakringskassan.se inför varje nytt år.
enum Rules {
    static let totalDays = 480
    static let perParent = 240
    static let sjukPerParent = 195
    static let lagstaPerParent = 45
    /// Dagar per förälder som inte kan överlåtas.
    static let reservedPerParent = 90
    static let maxTransfer = perParent - reservedPerParent
    static let maxDoubleDays = 60
    /// Dubbeldagar måste tas ut innan barnet fyllt 15 månader.
    static let doubleDaysMonthLimit = 15
    /// Max antal dagar som får sparas efter 4-årsdagen.
    static let maxSavedAfterFour = 96
    /// Dagar kan tas ut till dess barnet fyller 12 år.
    static let lastAgeYears = 12

    static let prisbasbelopp = 59_200.0
    static let lagstaPerDay = 180.0
    static let grundnivaPerDay = 250.0

    /// Föräldrapenning per dag (före skatt).
    static func dailyBenefit(monthlySalary: Double, level: LeaveLevel) -> Double {
        guard level == .sjukpenning else { return lagstaPerDay }
        let sgi = min(monthlySalary * 12, 10 * prisbasbelopp)
        let daily = (sgi * 0.97 * 0.8 / 365).rounded()
        return max(daily, grundnivaPerDay)
    }
}
