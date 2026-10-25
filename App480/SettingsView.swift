import SwiftUI

/// Formulärsektioner som delas av introduktion och inställningar.
struct HouseholdSections: View {
    @Binding var household: Household

    var body: some View {
        Section("Barnet") {
            TextField("Namn (valfritt)", text: $household.childName)
            DatePicker("Född / beräknat",
                       selection: $household.childBirthDate,
                       in: ...DayMath.addDays(300, to: .now),
                       displayedComponents: .date)
        }
        ParentSection(title: "Du", parent: $household.du)
        ParentSection(title: "Partner", parent: $household.partner)
        Section {
            Stepper(value: $household.transferToDu, in: -Rules.maxTransfer...Rules.maxTransfer, step: 5) {
                if household.transferToDu == 0 {
                    Text("Inga överlåtna dagar")
                } else if household.transferToDu > 0 {
                    Text("\(household.partner.name) → \(household.du.name): \(household.transferToDu) dagar")
                } else {
                    Text("\(household.du.name) → \(household.partner.name): \(-household.transferToDu) dagar")
                }
            }
        } header: {
            Text("Överlåtna dagar")
        } footer: {
            Text("De \(Rules.reservedPerParent) reserverade dagarna per förälder kan inte överlåtas.")
        }
        Section("Skatt") {
            LabeledContent("Ungefärlig skattesats") {
                Text(household.taxRate, format: .percent.precision(.fractionLength(0)))
            }
            Slider(value: $household.taxRate, in: 0.20...0.50, step: 0.01)
        }
    }
}

private struct ParentSection: View {
    let title: String
    @Binding var parent: Parent

    var body: some View {
        Section(title) {
            TextField("Namn", text: $parent.name)
            LabeledContent("Månadslön, brutto") {
                TextField("0", value: $parent.monthlySalary, format: .number.locale(.sv))
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
            }
            Toggle("Föräldralön från arbetsgivare", isOn: $parent.hasParentalPay)
            if parent.hasParentalPay {
                Stepper("Utfyllnad \(Int((parent.parentalPayPercent * 100).rounded())) %",
                        value: $parent.parentalPayPercent, in: 0...0.30, step: 0.01)
            }
            LabeledContent("Föräldrapenning/dag",
                           value: Rules.dailyBenefit(monthlySalary: parent.monthlySalary, level: .sjukpenning).kr)
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                CloudSection(cloud: store.cloud) { store.syncNow() }
                HouseholdSections(household: $store.household)
                Section("Påminnelser") {
                    Button("Tillåt notiser") { Notifications.requestAuthorization() }
                    Text("480 påminner 14 dagar före varje period som inte är ansökt, dagen före start och ett halvår före 4-årsdagen.")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                }
                Section("Om beräkningen") {
                    Text("Belopp för 2026: prisbasbelopp \(Int(Rules.prisbasbelopp)) kr, lägstanivå \(Int(Rules.lagstaPerDay)) kr/dag. Kontrollera alltid mot Försäkringskassan.")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                    Link("forsakringskassan.se", destination: URL(string: "https://www.forsakringskassan.se")!)
                }
            }
            .navigationTitle("Inställningar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Klar") { dismiss() }.bold()
                }
            }
        }
    }
}

struct OnboardingView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("480")
                            .font(.system(size: 52, weight: .heavy))
                        Text("Planera föräldradagarna tillsammans. Fyll i grunderna, allt går att ändra senare.")
                            .foregroundStyle(Theme.muted)
                    }
                    .padding(.vertical, 8)
                }
                if let remote = store.cloud.remoteHousehold(), remote.onboarded {
                    Section {
                        Button {
                            store.restoreFromCloud()
                        } label: {
                            Label("Hämta sparad plan från iCloud", systemImage: "icloud.and.arrow.down")
                                .bold()
                        }
                    } footer: {
                        Text("Det finns en plan sparad på ditt Apple-ID med \(remote.activePlan.periods.count) perioder. Hämta den i stället för att börja om.")
                    }
                }
                HouseholdSections(household: $store.household)
                Section {
                    Button {
                        Notifications.requestAuthorization()
                        store.household.onboarded = true
                    } label: {
                        Text("Kom igång").bold().frame(maxWidth: .infinity)
                    }
                }
            }
            .navigationTitle("Välkommen")
        }
    }
}

/// Kontostatus för iCloud.
struct CloudSection: View {
    @ObservedObject var cloud: CloudSync
    let onSync: () -> Void

    var body: some View {
        Section {
            if cloud.isAvailable {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sparas i iCloud").bold()
                        Text(cloud.lastSynced.map { "Senast synkad \($0.formatted(.dateTime.day().month(.abbreviated).hour().minute().locale(.sv)))" }
                             ?? "Synkas automatiskt när du ändrar något")
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                    }
                } icon: {
                    Image(systemName: "checkmark.icloud.fill").foregroundStyle(Theme.good)
                }
                Button("Synka nu", systemImage: "arrow.triangle.2.circlepath") { onSync() }
            } else {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Inte inloggad i iCloud").bold()
                        Text("Planen sparas bara på den här telefonen. Logga in på iCloud under iPhonens Inställningar så säkerhetskopieras den automatiskt.")
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                    }
                } icon: {
                    Image(systemName: "icloud.slash").foregroundStyle(Color(hex: 0x8A4A0B))
                }
            }
        } header: {
            Text("Konto")
        } footer: {
            Text("Planen sparas på ditt eget Apple-ID och följer med till ny telefon. Ingen annan kan se den.")
        }
        .onAppear { cloud.refreshAvailability() }
    }
}
