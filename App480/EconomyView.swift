import SwiftUI
import Charts

struct EconomyView: View {
    @EnvironmentObject var store: Store
    @State private var planID: UUID?

    var body: some View {
        let h = store.household
        let plan = h.plans.first { $0.id == (planID ?? h.activePlanID) } ?? h.activePlan
        let months = Calculator.economyMonths(h, plan: plan)
        let rows = Calculator.monthly(h, plan: plan, months: months)
        let normal = Calculator.normalMonthlyNet(h)
        let loss = rows.reduce(0.0) { $0 + ($1.total - normal) }

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if h.plans.count > 1 {
                        Picker("Scenario", selection: Binding(get: { plan.id }, set: { planID = $0 })) {
                            ForEach(h.plans) { Text($0.name).tag($0.id) }
                        }
                        .pickerStyle(.segmented)
                    }

                    if rows.isEmpty {
                        ContentUnavailableView("Inga kommande perioder",
                                               systemImage: "chart.bar",
                                               description: Text("Lägg till perioder i planen för att se hur hushållets inkomst påverkas."))
                            .card(radius: 22)
                    } else {
                        VStack(alignment: .leading, spacing: 14) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Skillnad mot vanlig lön, netto, \(months.first!.monthYear) – \(months.last!.monthYear)")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Theme.muted)
                                Text(loss.kr)
                                    .font(.system(size: 32, weight: .heavy))
                                    .monospacedDigit()
                            }
                            Chart {
                                ForEach(rows) { r in
                                    BarMark(x: .value("Månad", r.month, unit: .month), y: .value("Kr", r.du))
                                        .foregroundStyle(Theme.color(.du))
                                    BarMark(x: .value("Månad", r.month, unit: .month), y: .value("Kr", r.partner))
                                        .foregroundStyle(Theme.color(.partner))
                                }
                                if normal > 0 {
                                    RuleMark(y: .value("Vanlig", normal))
                                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
                                        .foregroundStyle(Theme.muted)
                                        .annotation(position: .top, alignment: .trailing) {
                                            Text("Vanligt netto \(normal.kr)")
                                                .font(.caption2.bold())
                                                .foregroundStyle(Theme.muted)
                                        }
                                }
                            }
                            .chartXAxis {
                                AxisMarks(values: .stride(by: .month)) { _ in
                                    AxisValueLabel(format: .dateTime.month(.narrow).locale(.sv))
                                }
                            }
                            .chartYAxis {
                                AxisMarks { value in
                                    AxisGridLine()
                                    AxisValueLabel {
                                        if let v = value.as(Double.self) {
                                            Text(v.formatted(.number.locale(.sv)))
                                        }
                                    }
                                }
                            }
                            .frame(height: 220)
                            HStack(spacing: 14) {
                                ForEach(ParentID.allCases) { id in
                                    HStack(spacing: 6) {
                                        RoundedRectangle(cornerRadius: 3).fill(Theme.color(id)).frame(width: 10, height: 10)
                                        Text("\(h.parent(id).name)")
                                    }
                                }
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.muted)
                        }
                        .card(radius: 22)
                    }

                    VStack(spacing: 0) {
                        Toggle(isOn: $store.household.du.hasParentalPay) {
                            VStack(alignment: .leading) {
                                Text("Föräldralön, \(h.du.name)").font(.subheadline.bold())
                                Text("Utfyllnad från arbetsgivaren").font(.caption).foregroundStyle(Theme.muted)
                            }
                        }
                        .frame(minHeight: 56)
                        Divider()
                        Toggle(isOn: $store.household.partner.hasParentalPay) {
                            VStack(alignment: .leading) {
                                Text("Föräldralön, \(h.partner.name)").font(.subheadline.bold())
                                Text("Utfyllnad från arbetsgivaren").font(.caption).foregroundStyle(Theme.muted)
                            }
                        }
                        .frame(minHeight: 56)
                        Divider()
                        NavigationLink {
                            Form { HouseholdSections(household: $store.household) }
                                .navigationTitle("Inkomster")
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text("Inkomster och skatt").font(.subheadline.bold())
                                    Text("Används för att räkna ersättningen").font(.caption).foregroundStyle(Theme.muted)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(Theme.muted)
                            }
                            .frame(minHeight: 56)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .tint(Theme.good)

                    Text("Uppskattning med \(Int(h.taxRate * 100)) % skatt och belopp för 2026. Föräldrapenning ersätter lön för de dagar du tar ut, helgdagar ger ersättning utan löneavdrag.")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .background(Theme.bg)
            .navigationTitle("Ekonomi")
        }
    }
}
