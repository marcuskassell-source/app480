import SwiftUI
import PhotosUI

struct ImportView: View {
    @EnvironmentObject var store: Store
    @State private var item: PhotosPickerItem?
    @State private var parent: ParentID = .du
    @State private var image: UIImage?
    @State private var lines: [String] = []
    @State private var parsed = ParsedFK()
    @State private var reading = false
    @State private var saved = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Ta en skärmbild av dina dagar på Mina sidor hos Försäkringskassan. 480 läser av siffrorna åt dig. Bilden läses på telefonen och sparas inte.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                }

                Section("Vems dagar?") {
                    Picker("Förälder", selection: $parent) {
                        ForEach(ParentID.allCases) { Text(store.household.parent($0).name).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if let snap = store.household.parent(parent).snapshot {
                        LabeledContent("Senast importerat", value: snap.date.dayMonthYear)
                    }
                }

                Section {
                    PhotosPicker(selection: $item, matching: .screenshots) {
                        Label(image == nil ? "Välj skärmbild" : "Välj annan bild", systemImage: "photo.on.rectangle")
                    }
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 240)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .accessibilityLabel("Vald skärmbild")
                    }
                    if reading {
                        ProgressView("Läser av …")
                    }
                }

                if image != nil && !reading {
                    Section {
                        NumberRow(label: "Kvar, sjukpenningnivå", value: $parsed.remainingSjuk, confident: parsed.foundSjuk)
                        NumberRow(label: "Kvar, lägstanivå", value: $parsed.remainingLagsta, confident: parsed.foundLagsta)
                        NumberRow(label: "Dubbeldagar uttagna", value: $parsed.doubleTaken, confident: parsed.foundDouble)
                    } header: {
                        Text("Stämmer det här?")
                    } footer: {
                        Text(parsed.allFound
                             ? "Kontrollera siffrorna innan du uppdaterar."
                             : "Några siffror kunde inte läsas säkert (markerade). Rätta dem innan du uppdaterar.")
                    }

                    Section {
                        Button {
                            apply()
                        } label: {
                            Text("Uppdatera planen").bold().frame(maxWidth: .infinity)
                        }
                    } footer: {
                        Text("Ändrar uttagna dagar för \(store.household.parent(parent).name). Planerade perioder ligger kvar.")
                    }

                    if !lines.isEmpty {
                        Section {
                            DisclosureGroup("Avläst text") {
                                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                                    Text(line).font(.caption).foregroundStyle(Theme.muted)
                                }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Importera")
            .onChange(of: item) { _, newItem in
                Task { await load(newItem) }
            }
            .alert("Planen är uppdaterad", isPresented: $saved) {
                Button("OK", role: .cancel) {}
            }
        }
    }

    @MainActor
    private func load(_ newItem: PhotosPickerItem?) async {
        guard let newItem,
              let data = try? await newItem.loadTransferable(type: Data.self),
              let ui = UIImage(data: data) else { return }
        image = ui
        reading = true
        let text = await ScreenshotReader.recognize(ui)
        lines = text
        parsed = FKParser.parse(text)
        reading = false
    }

    private func apply() {
        let alloc = Calculator.allocation(store.household, parent)
        let snap = FKSnapshot(
            date: .now,
            takenSjukpenning: max(0, alloc.sjuk - parsed.remainingSjuk),
            takenLagsta: max(0, alloc.lagsta - parsed.remainingLagsta),
            takenDouble: parsed.doubleTaken)
        store.setSnapshot(snap, for: parent)
        saved = true
    }
}

private struct NumberRow: View {
    let label: String
    @Binding var value: Int
    let confident: Bool

    var body: some View {
        HStack {
            Text(label)
            Spacer()
            TextField("0", value: $value, format: .number.locale(.sv))
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 64)
                .font(.body.weight(.bold))
            Image(systemName: confident ? "checkmark.circle.fill" : "exclamationmark.circle")
                .foregroundStyle(confident ? Theme.good : Color(hex: 0x8A4A0B))
                .accessibilityLabel(confident ? "Säker avläsning" : "Kontrollera värdet")
        }
    }
}
