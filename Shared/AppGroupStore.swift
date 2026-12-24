import Foundation

enum AppGroupStore {
    static let configuredGroupID = "group.com.yenify.app"
    static let snapshotKey = "yenify.widget.snapshot"
    static let pendingExpensesKey = "yenify.widget.pendingExpenses"

    static var suiteName: String {
        resolveSuiteName(infoDictionary: Bundle.main.infoDictionary ?? [:])
    }

    static var defaults: UserDefaults {
        UserDefaults(suiteName: suiteName) ?? .standard
    }

    static func resolveSuiteName(infoDictionary: [String: Any]) -> String {
        let configured = ((infoDictionary["AppGroupIdentifier"] as? String) ?? configuredGroupID)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let altGroups = ((infoDictionary["ALTAppGroups"] as? [String]) ?? [])
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.hasPrefix("group.") && !$0.isEmpty }

        if let match = altGroups.first(where: { $0 == configured || $0.hasPrefix(configured + ".") }) {
            return match
        }
        if altGroups.count == 1, let only = altGroups.first {
            return only
        }

        let provisioned = groupsFromEmbeddedProvision()
        if let match = provisioned.first(where: { $0 == configured || $0.hasPrefix(configured + ".") }) {
            if UserDefaults(suiteName: match) != nil {
                return match
            }
        }
        if let firstAvailable = provisioned.first(where: { UserDefaults(suiteName: $0) != nil }) {
            return firstAvailable
        }

        return configured
    }

    static func saveSnapshot(_ snapshot: WidgetSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: snapshotKey)
    }

    static func loadSnapshot() -> WidgetSnapshot {
        guard let data = defaults.data(forKey: snapshotKey),
              let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else {
            return .empty
        }
        return snapshot
    }

    static func enqueuePendingExpense(_ expense: PendingWidgetExpense) {
        var items = loadPendingExpenses()
        items.append(expense)
        savePendingExpenses(items)
    }

    static func loadPendingExpenses() -> [PendingWidgetExpense] {
        guard let data = defaults.data(forKey: pendingExpensesKey),
              let items = try? JSONDecoder().decode([PendingWidgetExpense].self, from: data) else {
            return []
        }
        return items
    }

    static func savePendingExpenses(_ items: [PendingWidgetExpense]) {
        guard let data = try? JSONEncoder().encode(items) else { return }
        defaults.set(data, forKey: pendingExpensesKey)
    }

    static func groupsFromEmbeddedProvision() -> [String] {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url) else {
            return []
        }
        let ascii = String(data: data, encoding: .isoLatin1) ?? ""
        guard let start = ascii.range(of: "<?xml"),
              let end = ascii.range(of: "</plist>") else {
            return []
        }
        let plistString = String(ascii[start.lowerBound..<end.upperBound])
        guard let plistData = plistString.data(using: .isoLatin1),
              let plist = try? PropertyListSerialization.propertyList(from: plistData, options: [], format: nil) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String] else {
            return []
        }
        return groups
    }
}
