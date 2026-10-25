import Foundation

/// Vilken förälder en period eller siffra gäller.
enum ParentID: String, Codable, CaseIterable, Identifiable {
    case du, partner
    var id: String { rawValue }
    var other: ParentID { self == .du ? .partner : .du }
}

/// Ersättningsnivå hos Försäkringskassan.
enum LeaveLevel: String, Codable, CaseIterable, Identifiable {
    case sjukpenning, lagsta
    var id: String { rawValue }
    var title: String { self == .sjukpenning ? "Sjukpenningnivå" : "Lägstanivå" }
}

/// Ögonblicksbild från FK:s Mina sidor (via skärmbildsimport).
/// Allt som togs ut fram till och med `date` ligger i siffrorna här.
struct FKSnapshot: Codable, Hashable {
    var date: Date
    var takenSjukpenning: Int
    var takenLagsta: Int
    var takenDouble: Int
}

struct Parent: Codable, Hashable {
    var name: String
    /// Bruttolön kr/månad – används för SGI och ersättning.
    var monthlySalary: Double = 0
    /// Föräldralön (utfyllnad) från arbetsgivaren.
    var hasParentalPay: Bool = false
    var parentalPayPercent: Double = 0.10
    var snapshot: FKSnapshot? = nil
}

struct LeavePeriod: Codable, Identifiable, Hashable {
    var id = UUID()
    var parent: ParentID
    var start: Date
    var end: Date
    /// 1–7. Dagarna läggs från måndag och framåt (5 = mån–fre, 7 = alla dagar).
    var daysPerWeek: Int = 5
    var level: LeaveLevel = .sjukpenning
    /// Dubbeldagar: båda föräldrarna är hemma, dagar dras från båda.
    var isDoubleDays: Bool = false
    var appliedAtFK: Bool = false
}

struct LeavePlan: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var periods: [LeavePeriod] = []
}

struct Household: Codable, Hashable {
    var childName: String
    var childBirthDate: Date
    var du: Parent
    var partner: Parent
    /// Överlåtna dagar från partner till du (negativt = från du till partner).
    var transferToDu: Int = 0
    /// Ungefärlig skattesats för nettoberäkning.
    var taxRate: Double = 0.32
    var plans: [LeavePlan]
    var activePlanID: UUID
    var onboarded: Bool = false

    func parent(_ id: ParentID) -> Parent { id == .du ? du : partner }

    mutating func update(_ id: ParentID, _ change: (inout Parent) -> Void) {
        if id == .du { change(&du) } else { change(&partner) }
    }

    var activePlan: LeavePlan {
        plans.first { $0.id == activePlanID } ?? plans[0]
    }

    static var empty: Household {
        let plan = LeavePlan(name: "Plan A")
        return Household(
            childName: "",
            childBirthDate: DayMath.cal.startOfDay(for: .now),
            du: Parent(name: "Du"),
            partner: Parent(name: "Partner"),
            plans: [plan],
            activePlanID: plan.id
        )
    }

    /// Exempeldata för widget-platshållare och förhandsvisningar.
    static var sample: Household {
        let d = DayMath.date
        var plan = LeavePlan(name: "Plan A")
        plan.periods = [
            LeavePeriod(parent: .du, start: d(2026, 5, 15), end: d(2026, 5, 28), daysPerWeek: 5, isDoubleDays: true, appliedAtFK: true),
            LeavePeriod(parent: .partner, start: d(2026, 5, 29), end: d(2026, 8, 31), daysPerWeek: 7, appliedAtFK: true),
            LeavePeriod(parent: .du, start: d(2026, 9, 1), end: d(2026, 10, 31), daysPerWeek: 4, appliedAtFK: true),
            LeavePeriod(parent: .du, start: d(2026, 11, 2), end: d(2027, 2, 26), daysPerWeek: 5),
            LeavePeriod(parent: .partner, start: d(2027, 3, 1), end: d(2027, 5, 28), daysPerWeek: 5),
            LeavePeriod(parent: .du, start: d(2027, 6, 7), end: d(2027, 8, 27), daysPerWeek: 3),
            LeavePeriod(parent: .partner, start: d(2028, 3, 1), end: d(2028, 5, 31), daysPerWeek: 2, level: .lagsta)
        ]
        var h = Household(
            childName: "",
            childBirthDate: d(2026, 5, 15),
            du: Parent(name: "Du", monthlySalary: 34_000, hasParentalPay: true),
            partner: Parent(name: "Partner", monthlySalary: 30_000),
            plans: [plan],
            activePlanID: plan.id
        )
        h.onboarded = true
        return h
    }
}
