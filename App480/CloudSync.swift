import Foundation

/// Säkerhetskopia och synk via iCloud (Key-Value Store) på användarens eget Apple-ID.
/// Ingen egen server och inget extra konto – planen följer med till ny telefon.
@MainActor
final class CloudSync: ObservableObject {
    private static let householdKey = "household.v1"
    private static let updatedKey = "household.updatedAt"
    private static let localUpdatedKey = "local.updatedAt"
    private static let lastSyncedKey = "cloud.lastSynced"

    private let kvs = NSUbiquitousKeyValueStore.default
    private let defaults = UserDefaults.standard
    private let enabled: Bool
    private var observer: NSObjectProtocol?

    @Published private(set) var lastSynced: Date?
    @Published private(set) var isAvailable = false

    /// Anropas när en nyare plan kommer från iCloud (t.ex. från en annan enhet).
    var onRemoteChange: ((Household) -> Void)?

    init(enabled: Bool = true) {
        self.enabled = enabled
        lastSynced = defaults.object(forKey: Self.lastSyncedKey) as? Date
        refreshAvailability()
        guard enabled else { return }
        observer = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: kvs, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.pullIfNewer() }
        }
        kvs.synchronize()
    }

    var localUpdatedAt: Date { defaults.object(forKey: Self.localUpdatedKey) as? Date ?? .distantPast }
    var remoteUpdatedAt: Date { kvs.object(forKey: Self.updatedKey) as? Date ?? .distantPast }

    func refreshAvailability() {
        isAvailable = FileManager.default.ubiquityIdentityToken != nil
    }

    func remoteHousehold() -> Household? {
        guard enabled, let data = kvs.data(forKey: Self.householdKey) else { return nil }
        return try? JSONDecoder().decode(Household.self, from: data)
    }

    /// Markerar att den lokala planen ändrats nu (så att äldre iCloud-data inte skriver över den).
    func touchLocal() {
        defaults.set(Date(), forKey: Self.localUpdatedKey)
    }

    func adoptRemoteTimestamp() {
        defaults.set(remoteUpdatedAt, forKey: Self.localUpdatedKey)
        markSynced()
    }

    func push(_ household: Household) {
        refreshAvailability()
        guard enabled, isAvailable, let data = try? JSONEncoder().encode(household) else { return }
        kvs.set(data, forKey: Self.householdKey)
        kvs.set(localUpdatedAt, forKey: Self.updatedKey)
        kvs.synchronize()
        markSynced()
    }

    func pullIfNewer() {
        refreshAvailability()
        guard enabled, remoteUpdatedAt > localUpdatedAt, let remote = remoteHousehold() else { return }
        adoptRemoteTimestamp()
        onRemoteChange?(remote)
    }

    func syncNow(current: Household) {
        kvs.synchronize()
        if remoteUpdatedAt > localUpdatedAt {
            pullIfNewer()
        } else {
            push(current)
        }
    }

    private func markSynced() {
        lastSynced = Date()
        defaults.set(lastSynced, forKey: Self.lastSyncedKey)
    }
}
