import SwiftUI
import Charts

struct OverviewView: View {
    @EnvironmentObject var store: Store
    @State private var showSettings = false

    var body: some View {
        let s = store.summary
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let next = s.nextPeriod {
                        NextPeriodCard(period: next)
                    } else {
                        EmptyPlanCard()
                    }
                    RingCard(summary: s)
                    HStack(spacing: 12) {
                        ParentCard(id: .du, summary: s.du)
                        ParentCard(id: .partner, summary: s.partner)
                    }
                    ForEach(s.warnings) { WarningCard(warning: $0) }
                    DoubleDaysCard(summary: s)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .background(Theme.bg)
            .navigationTitle("Översikt")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Inställningar")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: store.shareText) {
                        Image(systemName: "person.2")
                    }
                    .accessibilityLabel("Dela med partner")
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .onAppear { if DemoMode.openSettings { showSettings = true } }
        }
    }
}

private struct NextPeriodCard: View {
    @EnvironmentObject var store: Store
    let period: LeavePeriod

    var body: some View {
        let cal = DayMath.cal
        let today = cal.startOfDay(for: .now)
        let until = cal.dateComponents([.day], from: today, to: cal.startOfDay(for: period.start)).day ?? 0
        let name = period.isDoubleDays ? "Ni båda" : store.household.parent(period.parent).name
        let verb = name == "Du" ? "Du är" : "\(name) är"

        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(until > 0 ? "Nästa period · om \(until) dagar" : "Pågår nu")
                    .font(.caption.weight(.bold))
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.heroMuted)
                Text(until > 0 ? "\(verb) hemma från \(period.start.dayMonth)" : "\(verb) hemma till \(period.end.dayMonth)")
                    .font(.title3.bold())
                Text("\(period.daysPerWeek) dagar/vecka · \(period.level.title.lowercased()) · \(DayMath.days(period)) dagar")
                    .font(.subheadline)
                    .foregroundStyle(Theme.heroMuted)
            }
            HStack(spacing: 8) {
                Button {
                    var p = period
                    p.appliedAtFK.toggle()
                    store.upsert(p)
                } label: {
                    Label(period.appliedAtFK ? "Ansökt hos FK" : "Markera ansökt",
                          systemImage: period.appliedAtFK ? "checkmark.circle.fill" : "circle")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.ink)
                .background(Theme.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                Link(destination: URL(string: "https://www.forsakringskassan.se")!) {
                    Text("Öppna FK").frame(maxWidth: .infinity, minHeight: 44)
                }
                .foregroundStyle(Theme.bg)
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(hex: 0x4A5450)))
            }
            .font(.subheadline.bold())
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Theme.bg)
        .background(Theme.ink, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

private struct EmptyPlanCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Ingen kommande period").font(.headline)
            Text("Lägg till perioder under fliken Plan för att se dagar och ekonomi.")
                .font(.subheadline).foregroundStyle(Theme.muted)
        }
        .card(radius: 22)
    }
}

private struct Slice: Identifiable {
    let id: String
    let value: Int
    let color: Color
}

private struct RingCard: View {
    let summary: Summary

    var body: some View {
        let remaining = max(0, summary.totalRemaining)
        let slices = [
            Slice(id: "Uttagna", value: summary.totalTaken, color: Theme.taken),
            Slice(id: "Planerade", value: summary.totalPlanned, color: Theme.planned),
            Slice(id: "Kvar", value: remaining, color: Theme.track)
        ]
        VStack(spacing: 16) {
            Chart(slices) { s in
                SectorMark(angle: .value("Dagar", s.value), innerRadius: .ratio(0.8), angularInset: 1)
                    .foregroundStyle(s.color)
            }
            .chartLegend(.hidden)
            .frame(width: 170, height: 170)
            .overlay {
                VStack(spacing: 2) {
                    Text("\(summary.totalRemaining)")
                        .font(.system(size: 44, weight: .heavy))
                        .monospacedDigit()
                    Text("dagar att planera")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.muted)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Av \(Rules.totalDays) dagar: \(summary.totalTaken) uttagna, \(summary.totalPlanned) planerade, \(summary.totalRemaining) kvar att planera")

            HStack {
                ForEach(slices) { s in
                    VStack(spacing: 2) {
                        HStack(spacing: 6) {
                            Circle().fill(s.color).frame(width: 10, height: 10)
                                .overlay(Circle().stroke(Theme.line, lineWidth: s.id == "Kvar" ? 1 : 0))
                            Text(s.id).font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
                        }
                        Text("\(s.value)").font(.headline.weight(.heavy)).monospacedDigit()
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Text("Oplanerat: \(summary.unplannedSjuk) på sjukpenningnivå · \(summary.unplannedLagsta) på lägstanivå")
                .font(.footnote)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

private struct ParentCard: View {
    let id: ParentID
    let summary: ParentSummary

    var body: some View {
        let reservedOK = summary.reservedCovered >= Rules.reservedPerParent
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ParentDot(id: id, size: 12)
                Text(summary.name).font(.subheadline.bold()).lineLimit(1)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text("\(summary.remaining)")
                    .font(.system(size: 30, weight: .heavy))
                    .monospacedDigit()
                Text("kvar av \(summary.allocation)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.muted)
            }
            StackedBar(taken: summary.taken, planned: summary.planned, total: summary.allocation,
                       color: Theme.color(id), light: Theme.light(id))
            Label {
                Text(reservedOK ? "90 reserverade täckta" : "\(Rules.reservedPerParent - summary.reservedCovered) reserverade kvar")
            } icon: {
                Image(systemName: reservedOK ? "checkmark" : "exclamationmark.circle")
                    .foregroundStyle(reservedOK ? Theme.good : Color(hex: 0x8A4A0B))
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.muted)
        }
        .card()
    }
}

private struct DoubleDaysCard: View {
    let summary: Summary

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Dubbeldagar").font(.subheadline.bold())
                Spacer()
                Text("gäller till \(summary.doubleDeadline.monthYear)")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.muted)
            }
            StackedBar(taken: summary.doubleUsed, planned: 0, total: Rules.maxDoubleDays,
                       color: Theme.taken, light: Theme.planned)
            Text("\(summary.doubleUsed) av \(Rules.maxDoubleDays) använda · \(max(0, Rules.maxDoubleDays - summary.doubleUsed)) kvar")
                .font(.footnote)
                .foregroundStyle(Theme.muted)
        }
        .card()
    }
}

#Preview {
    let store = Store()
    store.household = .sample
    return OverviewView().environmentObject(store)
}
