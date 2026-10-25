import SwiftUI

struct PeriodEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var period: LeavePeriod

    init(period: LeavePeriod) {
        _period = State(initialValue: period)
    }

    var body: some View {
        let isNew = !store.contains(period.id)
        let salary = store.household.parent(period.parent).monthlySalary
        let perDay = Rules.dailyBenefit(monthlySalary: salary, level: period.level)

        NavigationStack {
            Form {
                Section {
                    Picker("Förälder", selection: $period.parent) {
                        ForEach(ParentID.allCases) { Text(store.household.parent($0).name).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Toggle("Dubbeldagar (båda hemma)", isOn: $period.isDoubleDays)
                }
                Section {
                    DatePicker("Från", selection: $period.start, displayedComponents: .date)
                    DatePicker("Till", selection: $period.end, in: period.start..., displayedComponents: .date)
                    Stepper("\(period.daysPerWeek) dagar/vecka", value: $period.daysPerWeek, in: 1...7)
                    Picker("Nivå", selection: $period.level) {
                        ForEach(LeaveLevel.allCases) { Text($0.title).tag($0) }
                    }
                } footer: {
                    Text("Dagarna läggs från måndag och framåt. 5 dagar/vecka = mån–fre.")
                }
                Section {
                    LabeledContent("Antal dagar", value: "\(DayMath.days(period))")
                    LabeledContent("Föräldrapenning/dag", value: perDay.kr)
                    Toggle("Ansökt hos Försäkringskassan", isOn: $period.appliedAtFK)
                }
                if !isNew {
                    Section {
                        Button("Ta bort period", role: .destructive) {
                            store.delete(period.id)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(isNew ? "Ny period" : "Ändra period")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: period.start) { _, newStart in
                if period.end < newStart { period.end = newStart }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Avbryt") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Spara") {
                        store.upsert(period)
                        dismiss()
                    }
                    .bold()
                }
            }
        }
    }
}
