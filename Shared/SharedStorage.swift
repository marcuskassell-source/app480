import Foundation
import WidgetKit

/// Sparar hushållet som JSON i App Group-containern så att widgeten kan läsa samma data.
enum SharedStorage {
    static let appGroup = "group.se.kassell.app480"

    static var fileURL: URL {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("household.json")
    }

    static func load() -> Household? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(Household.self, from: data)
    }

    static func save(_ household: Household) {
        guard let data = try? JSONEncoder().encode(household) else { return }
        try? data.write(to: fileURL, options: .atomic)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
