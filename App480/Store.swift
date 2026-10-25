import Foundation

@MainActor
final class Store: ObservableObject {
    @Published var household: Household {
        didSet {
            guard persist else { return }
            SharedStorage.save(household)
            Notifications.reschedule(household)
            if !applyingRemote {
                cloud.touchLocal()
                schedulePush()
            }
        }
    }

    let cloud: CloudSync
    private let persist: Bool
    private var applyingRemote = false
    private var pushTask: Task<Void, Never>?

    init(demo: Bool = false) {
        persist = !demo
        cloud = CloudSync(enabled: !demo)
        var h = demo ? Household.sample : (SharedStorage.load() ?? .empty)
        if !demo, let remote = cloud.remoteHousehold(),
           cloud.remoteUpdatedAt > cloud.localUpdatedAt || !h.onboarded {
            h = remote
            cloud.adoptRemoteTimestamp()
            SharedStorage.save(remote)
        }
        household = h
        if !demo {
            cloud.onRemoteChange = { [weak self] remote in self?.applyRemote(remote) }
        }
    }

    // MARK: iCloud

    private func schedulePush() {
        pushTask?.cancel()
        pushTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled, let self else { return }
            self.cloud.push(self.household)
        }
    }

    private func applyRemote(_ remote: Household) {
        applyingRemote = true
        household = remote
        applyingRemote = false
    }

    func restoreFromCloud() {
        guard let remote = cloud.remoteHousehold() else { return }
        cloud.adoptRemoteTimestamp()
        applyRemote(remote)
    }

    func syncNow() {
        cloud.syncNow(current: household)
    }

    var summary: Summary { Calculator.summary(household) }

    private var planIndex: Int {
        household.plans.firstIndex { $0.id == household.activePlanID } ?? 0
    }

    func upsert(_ period: LeavePeriod) {
        let i = planIndex
        if let j = household.plans[i].periods.firstIndex(where: { $0.id == period.id }) {
            household.plans[i].periods[j] = period
        } else {
            household.plans[i].periods.append(period)
        }
    }

    func delete(_ id: UUID) {
        household.plans[planIndex].periods.removeAll { $0.id == id }
    }

    func contains(_ id: UUID) -> Bool {
        household.activePlan.periods.contains { $0.id == id }
    }

    func duplicateActivePlan() {
        var copy = household.activePlan
        copy.id = UUID()
        let letter = Character(UnicodeScalar(UInt8(65 + min(household.plans.count, 25))))
        copy.name = "Plan \(letter)"
        household.plans.append(copy)
        household.activePlanID = copy.id
    }

    func deleteActivePlan() {
        guard household.plans.count > 1 else { return }
        let id = household.activePlanID
        household.plans.removeAll { $0.id == id }
        household.activePlanID = household.plans[0].id
    }

    func newPeriodDraft() -> LeavePeriod {
        let lastEnd = household.activePlan.periods.map(\.end).max()
        let start = lastEnd.map { DayMath.addDays(1, to: $0) } ?? DayMath.cal.startOfDay(for: .now)
        let end = DayMath.cal.date(byAdding: .month, value: 1, to: start)!
        let lastParent = household.activePlan.periods.max { $0.end < $1.end }?.parent
        return LeavePeriod(parent: lastParent?.other ?? .du, start: start, end: end)
    }

    func setSnapshot(_ snapshot: FKSnapshot, for id: ParentID) {
        household.update(id) { $0.snapshot = snapshot }
    }

    var shareText: String {
        let s = summary
        let title = household.childName.isEmpty ? "vår plan" : household.childName
        var lines = ["480 – \(title)"]
        for p in [s.du, s.partner] {
            lines.append("\(p.name): \(p.taken) uttagna, \(p.planned) planerade, \(p.remaining) kvar av \(p.allocation)")
        }
        if let next = s.nextPeriod {
            lines.append("Nästa: \(household.parent(next.parent).name) \(next.start.dayMonth)–\(next.end.dayMonth)")
        }
        return lines.joined(separator: "\n")
    }
}
