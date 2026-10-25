import SwiftUI

// MARK: - Data per dag

struct DayInfo {
    var du: LeaveLevel?
    var partner: LeaveLevel?
    var duPeriod: LeavePeriod?
    var partnerPeriod: LeavePeriod?
    var isDouble = false

    func level(_ id: ParentID) -> LeaveLevel? { id == .du ? du : partner }
    func period(_ id: ParentID) -> LeavePeriod? { id == .du ? duPeriod : partnerPeriod }
}

struct CalendarMarker: Identifiable {
    var id: String { title }
    let icon: String
    let title: String
}

enum CalendarMath {
    static func info(_ day: Date, periods: [LeavePeriod]) -> DayInfo {
        var i = DayInfo()
        for p in periods where DayMath.covers(p, day) && DayMath.isLeaveDay(day, daysPerWeek: p.daysPerWeek) {
            if p.isDoubleDays {
                i.isDouble = true
                if i.du == nil { i.du = p.level; i.duPeriod = p }
                if i.partner == nil { i.partner = p.level; i.partnerPeriod = p }
            } else if p.parent == .du, i.du == nil {
                i.du = p.level; i.duPeriod = p
            } else if p.parent == .partner, i.partner == nil {
                i.partner = p.level; i.partnerPeriod = p
            }
        }
        return i
    }

    /// 42 dagar (6 veckor) med start på måndagen på eller före den 1:a.
    static func gridDays(for month: Date) -> [Date] {
        let first = DayMath.monthStart(month)
        let start = DayMath.addDays(-DayMath.weekdayIndex(first), to: first)
        return (0..<42).map { DayMath.addDays($0, to: start) }
    }

    static func months(from: Date, to: Date) -> [Date] {
        var out: [Date] = []
        var m = DayMath.monthStart(from)
        while m <= to && out.count < 160 {
            out.append(m)
            m = DayMath.cal.date(byAdding: .month, value: 1, to: m)!
        }
        return out
    }

    static func markers(_ day: Date, household h: Household) -> [CalendarMarker] {
        let cal = DayMath.cal
        let birth = cal.startOfDay(for: h.childBirthDate)
        let child = h.childName.isEmpty ? "Barnet" : h.childName
        var out: [CalendarMarker] = []

        let b = cal.dateComponents([.month, .day], from: birth)
        let d = cal.dateComponents([.month, .day], from: day)
        if b.month == d.month && b.day == d.day && day >= birth {
            let age = cal.dateComponents([.year], from: birth, to: day).year ?? 0
            out.append(CalendarMarker(icon: "birthday.cake", title: age == 0 ? "\(child) föds" : "\(child) fyller \(age) år"))
        }
        let doubleLast = DayMath.addDays(-1, to: cal.date(byAdding: .month, value: Rules.doubleDaysMonthLimit, to: birth)!)
        if cal.isDate(day, inSameDayAs: doubleLast) {
            out.append(CalendarMarker(icon: "flag", title: "Sista dagen för dubbeldagar"))
        }
        let fourLast = DayMath.addDays(-1, to: cal.date(byAdding: .year, value: 4, to: birth)!)
        if cal.isDate(day, inSameDayAs: fourLast) {
            out.append(CalendarMarker(icon: "flag", title: "Sista dagen före 4-årsgränsen (max \(Rules.maxSavedAfterFour) dagar sparas)"))
        }
        return out
    }
}

// MARK: - Kalendervy

struct CalendarView: View {
    @EnvironmentObject var store: Store
    @State private var month: Date?
    @State private var selected: Date
    @State private var editing: LeavePeriod?
    private let months: [Date]
    private let weekdays = ["M", "T", "O", "T", "F", "L", "S"]
    private static let rowHeight: CGFloat = 64

    init(start: Date, selected: Date? = nil, household: Household) {
        let sel = DayMath.cal.startOfDay(for: selected ?? start)
        let birth = household.childBirthDate
        let lastEnd = household.activePlan.periods.map(\.end).max() ?? birth
        let fourYears = DayMath.cal.date(byAdding: .year, value: 4, to: birth)!
        let from = min(DayMath.cal.date(byAdding: .month, value: -2, to: birth)!, sel)
        let to = max(max(lastEnd, fourYears), sel)
        months = CalendarMath.months(from: from, to: to)
        _selected = State(initialValue: sel)
        _month = State(initialValue: DayMath.monthStart(sel))
    }

    private var currentMonth: Date { month ?? DayMath.monthStart(selected) }

    var body: some View {
        let h = store.household
        let periods = h.activePlan.periods
        let info = CalendarMath.info(selected, periods: periods)

        ScrollView {
            VStack(spacing: 16) {
                header
                monthSummary(periods: periods, household: h)

                VStack(spacing: 6) {
                    HStack(spacing: 0) {
                        ForEach(weekdays.indices, id: \.self) { i in
                            Text(weekdays[i])
                                .font(.caption.weight(.bold))
                                .foregroundStyle(i >= 5 ? Theme.muted.opacity(0.7) : Theme.muted)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: 0) {
                            ForEach(months, id: \.self) { m in
                                MonthGrid(month: m, household: h, periods: periods,
                                          selected: $selected, rowHeight: Self.rowHeight)
                                    .containerRelativeFrame(.horizontal)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.paging)
                    .scrollPosition(id: $month)
                    .scrollIndicators(.hidden)
                    .frame(height: Self.rowHeight * 6)
                }
                .padding(.vertical, 12)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

                legend

                DayDetail(day: selected, info: info,
                          markers: CalendarMath.markers(selected, household: h),
                          household: h,
                          onEdit: { editing = $0 },
                          onAdd: {
                              var p = store.newPeriodDraft()
                              p.start = selected
                              p.end = DayMath.addDays(27, to: selected)
                              editing = p
                          })
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Theme.bg)
        .navigationTitle("Kalender")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Idag") {
                    let today = DayMath.cal.startOfDay(for: .now)
                    withAnimation { month = DayMath.monthStart(today) }
                    selected = today
                }
            }
        }
        .sheet(item: $editing) { PeriodEditor(period: $0) }
        .onChange(of: month) { _, newMonth in
            guard let newMonth, DayMath.monthStart(selected) != newMonth else { return }
            let today = DayMath.cal.startOfDay(for: .now)
            selected = DayMath.monthStart(today) == newMonth ? today : newMonth
        }
        .task {
            guard DemoMode.autoplay else { return }
            for _ in 0..<3 {
                try? await Task.sleep(for: .seconds(2.5))
                step(1)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 0) {
                Text(currentMonth.formatted(.dateTime.month(.wide).locale(.sv)).capitalizedFirst)
                    .font(.system(size: 34, weight: .heavy))
                Text(currentMonth.formatted(.dateTime.year().locale(.sv)))
                    .font(.headline)
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            HStack(spacing: 4) {
                Button { step(-1) } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Föregående månad")
                Button { step(1) } label: {
                    Image(systemName: "chevron.right").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Nästa månad")
            }
            .font(.headline)
            .foregroundStyle(Theme.ink)
        }
        .padding(.top, 8)
    }

    private func step(_ delta: Int) {
        guard let i = months.firstIndex(of: currentMonth) else { return }
        let j = min(max(i + delta, 0), months.count - 1)
        withAnimation { month = months[j] }
    }

    private func monthSummary(periods: [LeavePeriod], household h: Household) -> some View {
        let days = CalendarMath.gridDays(for: currentMonth).filter { DayMath.monthStart($0) == currentMonth }
        let infos = days.map { CalendarMath.info($0, periods: periods) }
        let du = infos.filter { $0.du != nil }.count
        let partner = infos.filter { $0.partner != nil }.count
        let double = infos.filter(\.isDouble).count

        return HStack(spacing: 8) {
            chip(dot: Theme.color(.du), text: "\(h.du.name) \(du) d")
            chip(dot: Theme.color(.partner), text: "\(h.partner.name) \(partner) d")
            if double > 0 { chip(dot: Theme.taken, text: "Dubbel \(double) d") }
            Spacer(minLength: 0)
        }
    }

    private func chip(dot: Color, text: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(dot).frame(width: 8, height: 8)
            Text(text).font(.footnote.weight(.semibold)).monospacedDigit()
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Theme.card, in: Capsule())
    }

    private var legend: some View {
        HStack(spacing: 14) {
            HStack(spacing: 6) {
                HStack(spacing: 1) {
                    Capsule().fill(Theme.color(.du)).frame(width: 10, height: 6)
                    Capsule().fill(Theme.color(.partner)).frame(width: 10, height: 6)
                }
                Text("Uttagen")
            }
            HStack(spacing: 6) {
                HStack(spacing: 1) {
                    Capsule().fill(Theme.light(.du)).frame(width: 10, height: 6)
                    Capsule().fill(Theme.light(.partner)).frame(width: 10, height: 6)
                }
                Text("Planerad")
            }
            Label("Viktigt datum", systemImage: "flag.fill")
                .labelStyle(.titleAndIcon)
            Spacer(minLength: 0)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(Theme.muted)
        .padding(.horizontal, 4)
    }
}

// MARK: - Månadsrutnät

private struct MonthGrid: View {
    let month: Date
    let household: Household
    let periods: [LeavePeriod]
    @Binding var selected: Date
    let rowHeight: CGFloat

    var body: some View {
        let days = CalendarMath.gridDays(for: month)
        let infos = days.map { CalendarMath.info($0, periods: periods) }
        let today = DayMath.cal.startOfDay(for: .now)
        let monthStart = DayMath.monthStart(month)

        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 0) {
            ForEach(days.indices, id: \.self) { i in
                let day = days[i]
                let col = i % 7
                Button { selected = day } label: {
                    DayCell(
                        day: day,
                        info: infos[i],
                        prev: col > 0 ? infos[i - 1] : nil,
                        next: col < 6 ? infos[i + 1] : nil,
                        inMonth: DayMath.monthStart(day) == monthStart,
                        isToday: day == today,
                        isSelected: day == selected,
                        isPast: day <= today,
                        hasMarker: !CalendarMath.markers(day, household: household).isEmpty,
                        rowHeight: rowHeight)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct DayCell: View {
    let day: Date
    let info: DayInfo
    let prev: DayInfo?
    let next: DayInfo?
    let inMonth: Bool
    let isToday: Bool
    let isSelected: Bool
    let isPast: Bool
    let hasMarker: Bool
    let rowHeight: CGFloat

    var body: some View {
        let weekend = !DayMath.isWeekday(day)
        VStack(spacing: 4) {
            Text("\(DayMath.cal.component(.day, from: day))")
                .font(.callout.weight(isToday || isSelected ? .bold : .medium))
                .monospacedDigit()
                .foregroundStyle(isToday ? Theme.bg : (weekend ? Theme.muted : Theme.ink))
                .frame(width: 32, height: 32)
                .background {
                    if isToday {
                        Circle().fill(Theme.ink)
                    } else if isSelected {
                        Circle().stroke(Theme.ink, lineWidth: 1.5)
                    }
                }
            bar(.du)
            bar(.partner)
            Image(systemName: "flag.fill")
                .font(.system(size: 8))
                .foregroundStyle(hasMarker ? Color(hex: 0x8A4A0B) : .clear)
                .frame(height: 8)
        }
        .frame(maxWidth: .infinity)
        .frame(height: rowHeight, alignment: .top)
        .opacity(inMonth ? 1 : 0.3)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func bar(_ id: ParentID) -> some View {
        let on = info.level(id) != nil
        let joinLeft = on && prev?.level(id) != nil
        let joinRight = on && next?.level(id) != nil
        let r: CGFloat = 3
        let base = isPast ? Theme.color(id) : Theme.light(id)
        return UnevenRoundedRectangle(
            topLeadingRadius: joinLeft ? 0 : r,
            bottomLeadingRadius: joinLeft ? 0 : r,
            bottomTrailingRadius: joinRight ? 0 : r,
            topTrailingRadius: joinRight ? 0 : r)
            .fill(on ? base.opacity(info.level(id) == .lagsta ? 0.55 : 1) : Color.clear)
            .frame(height: 6)
            .padding(.leading, joinLeft ? 0 : 4)
            .padding(.trailing, joinRight ? 0 : 4)
    }

    private var accessibilityText: String {
        var parts = [day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(.sv))]
        if info.du != nil { parts.append("Du hemma") }
        if info.partner != nil { parts.append("Partner hemma") }
        if hasMarker { parts.append("viktigt datum") }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Dagdetalj

private struct DayDetail: View {
    let day: Date
    let info: DayInfo
    let markers: [CalendarMarker]
    let household: Household
    let onEdit: (LeavePeriod) -> Void
    let onAdd: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(.sv)).capitalizedFirst)
                .font(.title3.bold())

            ForEach(markers) { m in
                Label(m.title, systemImage: m.icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.warnInk)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.warnBg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            ForEach(ParentID.allCases) { id in
                row(id)
            }

            Button(action: onAdd) {
                Label("Ny period från \(day.shortDayMonth)", systemImage: "plus")
                    .font(.subheadline.bold())
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.ink)
        }
        .card(radius: 22)
    }

    @ViewBuilder
    private func row(_ id: ParentID) -> some View {
        let p = info.period(id)
        let level = info.level(id)
        let parent = household.parent(id)
        Button {
            if let p { onEdit(p) }
        } label: {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(level != nil ? Theme.color(id) : Theme.track)
                    .frame(width: 6, height: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(parent.name).font(.subheadline.bold())
                    Text(status(p: p, level: level)).font(.footnote).foregroundStyle(Theme.muted)
                }
                Spacer()
                if let level {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(Rules.dailyBenefit(monthlySalary: parent.monthlySalary, level: level).kr)
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                        Text("före skatt").font(.caption2).foregroundStyle(Theme.muted)
                    }
                    Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Theme.muted)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(p == nil)
    }

    private func status(p: LeavePeriod?, level: LeaveLevel?) -> String {
        guard let p, let level else {
            return DayMath.isWeekday(day) ? "Arbetar" : "Helg"
        }
        var s = "Hemma · \(level.title.lowercased())"
        if info.isDouble { s += " · dubbeldag" }
        s += " · \(p.start.shortDayMonth)–\(p.end.shortDayMonth)"
        return s
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
