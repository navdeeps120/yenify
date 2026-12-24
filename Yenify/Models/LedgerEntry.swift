import Foundation
import SwiftData

@Model
final class LedgerEntry {
    var id: UUID
    var kindRaw: String
    var date: Date
    var title: String = ""
    var note: String
    var payee: String

    var accountID: UUID
    var counterAccountID: UUID?
    var categoryID: UUID?

    var originalAmount: Decimal
    var originalCurrency: String
    var accountAmount: Decimal
    var accountCurrency: String
    var counterAmount: Decimal?
    var counterCurrency: String?

    var fxFromCurrency: String?
    var fxToCurrency: String?
    var fxRate: Decimal?

    var jpyAmount: Decimal
    var parentEntryID: UUID?
    var isATM: Bool
    var createdAt: Date

    init(
        id: UUID = UUID(),
        kind: EntryKind,
        date: Date,
        title: String = "",
        note: String = "",
        payee: String = "",
        accountID: UUID,
        counterAccountID: UUID? = nil,
        categoryID: UUID? = nil,
        originalAmount: Decimal,
        originalCurrency: String,
        accountAmount: Decimal,
        accountCurrency: String,
        counterAmount: Decimal? = nil,
        counterCurrency: String? = nil,
        fxFromCurrency: String? = nil,
        fxToCurrency: String? = nil,
        fxRate: Decimal? = nil,
        jpyAmount: Decimal,
        parentEntryID: UUID? = nil,
        isATM: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.kindRaw = kind.rawValue
        self.date = date
        self.title = title
        self.note = note
        self.payee = payee
        self.accountID = accountID
        self.counterAccountID = counterAccountID
        self.categoryID = categoryID
        self.originalAmount = Money.round2(originalAmount)
        self.originalCurrency = originalCurrency
        self.accountAmount = Money.round2(accountAmount)
        self.accountCurrency = accountCurrency
        self.counterAmount = counterAmount.map(Money.round2)
        self.counterCurrency = counterCurrency
        self.fxFromCurrency = fxFromCurrency
        self.fxToCurrency = fxToCurrency
        self.fxRate = fxRate
        self.jpyAmount = Money.round2(jpyAmount)
        self.parentEntryID = parentEntryID
        self.isATM = isATM
        self.createdAt = createdAt
    }

    var kind: EntryKind {
        get { EntryKind(rawValue: kindRaw) ?? .expense }
        set { kindRaw = newValue.rawValue }
    }

    var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if !payee.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return payee }
        if !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return note }
        return kind.title
    }
}
