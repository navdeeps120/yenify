import Foundation
import SwiftData

@Model
final class Account {
    var id: UUID
    var name: String
    var typeRaw: String
    var currencyCode: String
    var openingBalance: Decimal
    var isArchived: Bool
    var sortOrder: Int
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        type: AccountType,
        currencyCode: String,
        openingBalance: Decimal,
        isArchived: Bool = false,
        sortOrder: Int = 0,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.typeRaw = type.rawValue
        self.currencyCode = currencyCode
        self.openingBalance = Money.round2(openingBalance)
        self.isArchived = isArchived
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }

    var type: AccountType {
        get { AccountType(rawValue: typeRaw) ?? .bank }
        set { typeRaw = newValue.rawValue }
    }
}
