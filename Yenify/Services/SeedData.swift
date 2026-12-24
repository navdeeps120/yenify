import Foundation
import SwiftData

enum SeedData {
    static let defaultCategories: [(String, Bool)] = [
        ("Food", false),
        ("Transport", false),
        ("Shopping", false),
        ("Bills", false),
        ("Health", false),
        ("Entertainment", false),
        ("Fees", true),
        ("Other", false)
    ]

    static func bootstrapIfNeeded(in context: ModelContext) {
        RateTable.ensureDefaults(in: context)

        let categories = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        if categories.isEmpty {
            for (index, item) in defaultCategories.enumerated() {
                context.insert(Category(name: item.0, isFeeCategory: item.1, sortOrder: index))
            }
        } else if !categories.contains(where: \.isFeeCategory) {
            context.insert(Category(name: "Fees", isFeeCategory: true, sortOrder: categories.count))
        }

        let accounts = (try? context.fetch(FetchDescriptor<Account>())) ?? []
        if accounts.isEmpty {
            context.insert(
                Account(
                    name: "Cash",
                    type: .cash,
                    currencyCode: Money.homeCurrency,
                    openingBalance: 0,
                    sortOrder: 0
                )
            )
        }

        try? context.save()
    }

    static func feeCategory(in context: ModelContext) -> Category? {
        let categories = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        return categories.first(where: \.isFeeCategory)
    }
}
