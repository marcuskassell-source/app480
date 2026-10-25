import Foundation

struct ParentSummary: Hashable {
    var name: String
    var sjukAllocation: Int
    var lagstaAllocation: Int
    var takenSjuk: Int
    var takenLagsta: Int
    var plannedSjuk: Int
    var plannedLagsta: Int

    var allocation: Int { sjukAllocation + lagstaAllocation }
    var taken: Int { takenSjuk + takenLagsta }
    var planned: Int { plannedSjuk + plannedLagsta }
    /// Dagar som varken är uttagna eller planerade.
    var remaining: Int { allocation - taken - planned }
    var unplannedSjuk: Int { sjukAllocation - takenSjuk - plannedSjuk }
    var unplannedLagsta: Int { lagstaAllocation - takenLagsta - plannedLagsta }
    var reservedCovered: Int { min(Rules.reservedPerParent, takenSjuk + plannedSjuk) }
}

enum Severity: Hashable { case info, warning, error }

struct RuleWarning: Identifiable, Hashable {
    var id: String { title }
    let title: String
    let detail: String
    let severity: Severity
}

struct Summary {
    var du: ParentSummary
    var partner: ParentSummary
    var doubleUsed: Int
    var doubleDeadline: Date
    var fourYearDate: Date
    var mustUseBeforeFour: Int
    var nextPeriod: LeavePeriod?
    var warnings: [RuleWarning]

    func of(_ id: ParentID) -> ParentSummary { id == .du ? du : partner }
    var totalTaken: Int { du.taken + partner.taken }
    var totalPlanned: Int { du.planned + partner.planned }
    var totalRemaining: Int { du.remaining + partner.remaining }
    var unplannedSjuk: Int { du.unplannedSjuk + partner.unplannedSjuk }
    var unplannedLagsta: Int { du.unplannedLagsta + partner.unplannedLagsta }
}

struct MonthIncome: Identifiable {
    var id: Date { month }
    let month: Date
    let du: Double
    let partner: Double
    var total: Double { du + partner }
}

enum Calculator {
    static func allocation(_ h: Household, _ id: ParentID) -> (sjuk: Int, lagsta: Int) {
        let t = id == .du ? h.transferToDu : -h.transferToDu
        return (Rules.sjukPerParent + t, Rules.lagstaPerParent)
    }

    /// Dagar som påverkar en förälders konto: egna perioder plus alla dubbeldagar.
    static func usage(_ periods: [LeavePeriod], parent: ParentID, level: LeaveLevel, from: Date?, to: Date?) -> Int {
        periods
            .filter { ($0.parent == parent || $0.isDoubleDays) && $0.level == level }
            .reduce(0) { $0 + DayMath.days($1, from: from, to: to) }
    }

    static func summary(_ h: Household, plan: LeavePlan? = nil, today: Date = .now) -> Summary {
        let periods = (plan ?? h.activePlan).periods
        let cal = DayMath.cal
        let today0 = cal.startOfDay(for: today)
        let tomorrow = DayMath.addDays(1, to: today0)
        let fourYear = cal.date(byAdding: .year, value: 4, to: cal.startOfDay(for: h.childBirthDate))!
        let dayBeforeFour = DayMath.addDays(-1, to: fourYear)

        func build(_ id: ParentID) -> (ParentSummary, usedBeforeFour: Int) {
            let p = h.parent(id)
            let snap = p.snapshot
            let after: Date? = snap.map { DayMath.addDays(1, to: $0.date) }
            let alloc = allocation(h, id)

            func taken(_ l: LeaveLevel) -> Int {
                let base = snap.map { l == .sjukpenning ? $0.takenSjukpenning : $0.takenLagsta } ?? 0
                return base + usage(periods, parent: id, level: l, from: after, to: today0)
            }
            func planned(_ l: LeaveLevel) -> Int {
                let from = max(tomorrow, after ?? tomorrow)
                return usage(periods, parent: id, level: l, from: from, to: nil)
            }

            let s = ParentSummary(
                name: p.name,
                sjukAllocation: alloc.sjuk,
                lagstaAllocation: alloc.lagsta,
                takenSjuk: taken(.sjukpenning),
                takenLagsta: taken(.lagsta),
                plannedSjuk: planned(.sjukpenning),
                plannedLagsta: planned(.lagsta)
            )
            let base = snap.map { $0.takenSjukpenning + $0.takenLagsta } ?? 0
            let used = base + LeaveLevel.allCases.reduce(0) {
                $0 + usage(periods, parent: id, level: $1, from: after, to: dayBeforeFour)
            }
            return (s, used)
        }

        let (du, duBeforeFour) = build(.du)
        let (partner, partnerBeforeFour) = build(.partner)

        // Dubbeldagar
        let snaps = [h.du.snapshot, h.partner.snapshot].compactMap { $0 }
        let doubleBase = snaps.map(\.takenDouble).max() ?? 0
        let doubleAfter: Date? = snaps.map(\.date).max().map { DayMath.addDays(1, to: $0) }
        let doublePeriods = periods.filter(\.isDoubleDays)
        let doubleUsed = doubleBase + doublePeriods.reduce(0) { $0 + DayMath.days($1, from: doubleAfter, to: nil) }
        let doubleDeadline = cal.date(byAdding: .month, value: Rules.doubleDaysMonthLimit, to: cal.startOfDay(for: h.childBirthDate))!

        // 4-årsregeln
        let leftAtFour = Rules.totalDays - duBeforeFour - partnerBeforeFour
        let mustUse = today0 < fourYear ? max(0, leftAtFour - Rules.maxSavedAfterFour) : 0

        // Varningar
        var w: [RuleWarning] = []
        if mustUse > 0 {
            w.append(RuleWarning(
                title: "\(mustUse) dagar måste tas ut före \(fourYear.monthYear)",
                detail: "Efter 4-årsdagen får högst \(Rules.maxSavedAfterFour) dagar sparas. Resten går förlorade.",
                severity: .warning))
        }
        for s in [du, partner] where s.takenSjuk + s.plannedSjuk < Rules.reservedPerParent {
            let missing = Rules.reservedPerParent - s.takenSjuk - s.plannedSjuk
            w.append(RuleWarning(
                title: "\(s.name): \(missing) reserverade dagar oplanerade",
                detail: "De 90 reserverade dagarna kan inte överlåtas och går förlorade om de inte tas ut.",
                severity: .info))
        }
        for s in [du, partner] where s.remaining < 0 {
            w.append(RuleWarning(
                title: "\(s.name) har planerat \(-s.remaining) dagar för mycket",
                detail: "Minska perioderna eller överlåt dagar från den andra föräldern.",
                severity: .error))
        }
        if doubleUsed > Rules.maxDoubleDays {
            w.append(RuleWarning(
                title: "För många dubbeldagar",
                detail: "Ni har \(doubleUsed) dubbeldagar. Max är \(Rules.maxDoubleDays).",
                severity: .error))
        }
        if doublePeriods.contains(where: { cal.startOfDay(for: $0.end) >= doubleDeadline }) {
            w.append(RuleWarning(
                title: "Dubbeldagar efter 15 månader",
                detail: "Dubbeldagar måste tas ut före \(doubleDeadline.dayMonthYear).",
                severity: .error))
        }
        let twelve = cal.date(byAdding: .year, value: Rules.lastAgeYears, to: cal.startOfDay(for: h.childBirthDate))!
        if periods.contains(where: { $0.end >= twelve }) {
            w.append(RuleWarning(
                title: "Period efter 12-årsdagen",
                detail: "Föräldrapenning kan bara tas ut tills barnet fyller 12.",
                severity: .error))
        }
        if abs(h.transferToDu) > Rules.maxTransfer {
            w.append(RuleWarning(
                title: "För många överlåtna dagar",
                detail: "Högst \(Rules.maxTransfer) dagar kan överlåtas per förälder.",
                severity: .error))
        }

        let next = periods
            .filter { cal.startOfDay(for: $0.end) >= today0 }
            .sorted { $0.start < $1.start }
            .first

        return Summary(
            du: du, partner: partner,
            doubleUsed: doubleUsed, doubleDeadline: doubleDeadline,
            fourYearDate: fourYear, mustUseBeforeFour: mustUse,
            nextPeriod: next, warnings: w)
    }

    // MARK: Ekonomi

    static func normalMonthlyNet(_ h: Household) -> Double {
        (h.du.monthlySalary + h.partner.monthlySalary) * (1 - h.taxRate)
    }

    /// Månader från nu till sista planerade periodens slut (max 24).
    static func economyMonths(_ h: Household, plan: LeavePlan, today: Date = .now) -> [Date] {
        guard let lastEnd = plan.periods.map(\.end).max(), lastEnd >= DayMath.cal.startOfDay(for: today) else { return [] }
        var m = DayMath.monthStart(today)
        var out: [Date] = []
        while m <= lastEnd && out.count < 24 {
            out.append(m)
            m = DayMath.cal.date(byAdding: .month, value: 1, to: m)!
        }
        return out
    }

    /// Ungefärlig nettoinkomst för en förälder en viss månad.
    static func income(_ h: Household, plan: LeavePlan, parent id: ParentID, month: Date) -> Double {
        let cal = DayMath.cal
        let p = h.parent(id)
        let interval = cal.dateInterval(of: .month, for: month)!
        let relevant = plan.periods.filter {
            ($0.parent == id || $0.isDoubleDays) && $0.end >= interval.start && $0.start < interval.end
        }
        var d = interval.start
        var workdays = 0
        var workdaysOff = 0
        var benefit = 0.0
        while d < interval.end {
            let weekday = DayMath.isWeekday(d)
            if weekday { workdays += 1 }
            if let per = relevant.first(where: { DayMath.covers($0, d) && DayMath.isLeaveDay(d, daysPerWeek: $0.daysPerWeek) }) {
                benefit += Rules.dailyBenefit(monthlySalary: p.monthlySalary, level: per.level)
                if weekday { workdaysOff += 1 }
            }
            d = cal.date(byAdding: .day, value: 1, to: d)!
        }
        let off = workdays > 0 ? Double(workdaysOff) / Double(workdays) : 0
        let salary = p.monthlySalary * (1 - off)
        let topUp = p.hasParentalPay ? p.monthlySalary * p.parentalPayPercent * off : 0
        return (salary + benefit + topUp) * (1 - h.taxRate)
    }

    static func monthly(_ h: Household, plan: LeavePlan, months: [Date]) -> [MonthIncome] {
        months.map {
            MonthIncome(
                month: $0,
                du: income(h, plan: plan, parent: .du, month: $0),
                partner: income(h, plan: plan, parent: .partner, month: $0))
        }
    }
}
