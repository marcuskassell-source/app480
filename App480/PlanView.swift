import SwiftUI

struct PlanView: View {
    @EnvironmentObject var store: Store
    @State private var editing: LeavePeriod?
    @State private var calendarStart: Date?

    var body: some View {
        let h = store.household
        let s = store.summary
        let sorted = h.activePlan.periods.sorted { $0.start < $1.start }

        NavigationStack {
            List {
                Section {
                    LeaveTimeline(household: h, plan: h.activePlan) { m in
                        calendarStart = m
                    }
                    .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
                    Button {
                        calendarStart = DayMath.cal.startOfDay(for: .now)
                    } label: {
                        Label("Öppna kalendern", systemImage: "calendar")
                            .font(.subheadline.bold())
                    }
                }
                Section {
                    ForEach(ParentID.allCases) { id in
                        LabeledContent {
                            Text("\(s.of(id).taken + s.of(id).planned) dagar").monospacedDigit()
                        } label: {
                            HStack(spacing: 8) {
                                ParentDot(id: id)
                                Text("\(h.parent(id).name) hemma totalt")
                            }
                        }
                    }
                }
                Section("Perioder") {
                    if sorted.isEmpty {
                        Text("Inga perioder ännu. Tryck på + för att lägga till.")
                            .foregroundStyle(Theme.muted)
                    }
                    ForEach(sorted) { p in
                        Button { editing = p } label: {
                            PeriodRow(period: p, household: h)
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        for i in offsets { store.delete(sorted[i].id) }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Plan")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Picker("Plan", selection: $store.household.activePlanID) {
                            ForEach(store.household.plans) { Text($0.name).tag($0.id) }
                        }
                        Button("Duplicera som ny plan", systemImage: "plus.square.on.square") {
                            store.duplicateActivePlan()
                        }
                        if store.household.plans.count > 1 {
                            Button("Ta bort denna plan", systemImage: "trash", role: .destructive) {
                                store.deleteActivePlan()
                            }
                        }
                    } label: {
                        Label(h.activePlan.name, systemImage: "square.stack")
                            .labelStyle(.titleAndIcon)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack {
                        Button { calendarStart = DayMath.cal.startOfDay(for: .now) } label: {
                            Label("Kalender", systemImage: "calendar")
                        }
                        Button { editing = store.newPeriodDraft() } label: {
                            Label("Ny period", systemImage: "plus")
                        }
                    }
                }
            }
            .sheet(item: $editing) { p in
                PeriodEditor(period: p)
            }
            .navigationDestination(item: $calendarStart) { start in
                CalendarView(start: start, selected: DemoMode.selectedDay, household: store.household)
            }
            .onAppear {
                if DemoMode.openCalendar && calendarStart == nil {
                    calendarStart = DemoMode.selectedDay ?? DayMath.cal.startOfDay(for: .now)
                }
            }
        }
    }
}

struct PeriodRow: View {
    let period: LeavePeriod
    let household: Household

    private var status: (String, Color, Color) {
        let today = DayMath.cal.startOfDay(for: .now)
        if period.end < today { return ("Uttagen", Theme.track, Theme.taken) }
        if period.start <= today { return ("Pågår", Theme.ink, Theme.bg) }
        if period.appliedAtFK { return ("Ansökt", Theme.infoBg, Theme.infoInk) }
        return ("Planerad", Theme.warnBg, Theme.warnInk)
    }

    private var detail: String {
        let who = period.isDoubleDays ? "Båda" : household.parent(period.parent).name
        var text = "\(who) · \(period.daysPerWeek) dagar/vecka"
        if period.isDoubleDays { text += " · dubbeldagar" }
        if period.level == .lagsta { text += " · lägstanivå" }
        return text
    }

    var body: some View {
        let st = status
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 3)
                .fill(period.isDoubleDays ? Theme.taken : Theme.color(period.parent))
                .frame(width: 6, height: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(period.start.shortDayMonth) – \(period.end.dayMonthYear)")
                    .font(.subheadline.bold())
                Text(detail).font(.footnote).foregroundStyle(Theme.muted)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("\(DayMath.days(period)) d").font(.subheadline.weight(.heavy)).monospacedDigit()
                StatusPill(text: st.0, bg: st.1, fg: st.2)
            }
        }
        .contentShape(Rectangle())
    }
}

struct LeaveTimeline: View {
    let household: Household
    let plan: LeavePlan
    var onSelectMonth: (Date) -> Void = { _ in }

    private enum Cell { case none, taken, planned }

    private var months: [Date] {
        let cal = DayMath.cal
        let first = DayMath.monthStart(household.childBirthDate)
        let minEnd = cal.date(byAdding: .month, value: 15, to: first)!
        let lastEnd = max(plan.periods.map(\.end).max() ?? minEnd, minEnd)
        var out: [Date] = []
        var m = first
        while m <= lastEnd && out.count < 72 {
            out.append(m)
            m = cal.date(byAdding: .month, value: 1, to: m)!
        }
        return out
    }

    private func cell(_ id: ParentID, _ month: Date) -> Cell {
        let start = DayMath.monthStart(month)
        let last = DayMath.monthLastDay(month)
        let today = DayMath.cal.startOfDay(for: .now)
        let rel = plan.periods.filter { $0.parent == id || $0.isDoubleDays }
        let past = rel.reduce(0) { $0 + DayMath.days($1, from: start, to: min(last, today)) }
        if past > 0 { return .taken }
        let future = rel.reduce(0) { $0 + DayMath.days($1, from: max(start, DayMath.addDays(1, to: today)), to: last) }
        return future > 0 ? .planned : .none
    }

    private func cellColor(_ c: Cell, _ id: ParentID) -> Color {
        switch c {
        case .taken: Theme.color(id)
        case .planned: Theme.light(id)
        case .none: Color(hex: 0xEFECE5)
        }
    }

    var body: some View {
        let ms = months
        let now = DayMath.monthStart(.now)
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                Grid(horizontalSpacing: 3, verticalSpacing: 8) {
                    GridRow {
                        Color.clear.frame(width: 60, height: 1)
                        ForEach(ms, id: \.self) { m in
                            VStack(spacing: 2) {
                                Text(m.formatted(.dateTime.month(.narrow).locale(.sv)))
                                    .font(.caption2.bold())
                                    .foregroundStyle(Theme.muted)
                                Circle().fill(m == now ? Theme.ink : .clear).frame(width: 4, height: 4)
                            }
                            .frame(width: 18)
                        }
                    }
                    ForEach(ParentID.allCases) { id in
                        GridRow {
                            HStack(spacing: 6) {
                                ParentDot(id: id, size: 8)
                                Text(household.parent(id).name).font(.caption.bold()).lineLimit(1)
                            }
                            .frame(width: 60, alignment: .leading)
                            ForEach(ms, id: \.self) { m in
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(cellColor(cell(id, m), id))
                                    .frame(width: 18, height: 28)
                                    .contentShape(Rectangle())
                                    .onTapGesture { onSelectMonth(m) }
                            }
                        }
                    }
                }
            }
            HStack(spacing: 14) {
                legend(taken: true, "Uttagen")
                legend(taken: false, "Planerad")
                HStack(spacing: 6) {
                    Circle().fill(Theme.ink).frame(width: 4, height: 4)
                    Text("Idag")
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.muted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tidslinje per månad för båda föräldrarna. Tryck på en månad för att öppna kalendern.")
    }

    private func legend(taken: Bool, _ t: String) -> some View {
        HStack(spacing: 6) {
            HStack(spacing: 1) {
                ForEach(ParentID.allCases) { id in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(taken ? Theme.color(id) : Theme.light(id))
                        .frame(width: 8, height: 10)
                }
            }
            Text(t)
        }
    }
}
