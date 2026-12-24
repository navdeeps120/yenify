import Foundation

struct WidgetAccountOption: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var currency: String
}

struct WidgetCategoryOption: Codable, Hashable, Identifiable {
    var id: String
    var name: String
}

struct WidgetSnapshot: Codable, Hashable {
    var monthSpendJPY: String
    var budgetRemainingJPY: String
    var totalJPY: String
    var accounts: [WidgetAccountOption]
    var categories: [WidgetCategoryOption]
    var updatedAt: Date

    static let empty = WidgetSnapshot(
        monthSpendJPY: "0.00",
        budgetRemainingJPY: "0.00",
        totalJPY: "0.00",
        accounts: [],
        categories: [],
        updatedAt: Date()
    )
}

struct PendingWidgetExpense: Codable, Hashable, Identifiable {
    var id: UUID
    var amount: String
    var currency: String
    var accountID: String
    var categoryID: String
    var createdAt: Date
}
