import Foundation
import SwiftData

struct EntryDraft {
    var kind: EntryKind
    var date: Date
    var title: String
    var note: String
    var payee: String
    var account: Account
    var counterAccount: Account?
    var category: Category?
    var originalAmount: Decimal
    var originalCurrency: String
    var fxRate: Decimal?
    var counterAmountOverride: Decimal?
    var includeFee: Bool
    var feeAmount: Decimal
    var isATM: Bool
}

enum EntryWriterError: LocalizedError {
    case invalidAmount
    case missingRate
    case missingCategory
    case missingDestination
    case missingPayee
    case sameAccount
    case missingFeeCategory
    case missingTitle

    var errorDescription: String? {
        switch self {
        case .invalidAmount: return "Enter an amount greater than 0."
        case .missingRate: return "Enter a conversion rate."
        case .missingCategory: return "Choose a category."
        case .missingDestination: return "Choose a destination account."
        case .missingPayee: return "Enter the other person's name."
        case .sameAccount: return "Choose two different accounts."
        case .missingFeeCategory: return "Fees category is missing."
        case .missingTitle: return "Enter a title for this transaction."
        }
    }
}

enum EntryWriter {
    static func save(_ draft: EntryDraft, context: ModelContext, table: [String: Decimal]) throws {
        guard draft.originalAmount > 0 else { throw EntryWriterError.invalidAmount }
        guard !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw EntryWriterError.missingTitle
        }

        switch draft.kind {
        case .expense, .income:
            try saveSimple(draft, context: context, table: table)
        case .ownTransfer:
            try saveOwnTransfer(draft, context: context, table: table)
        case .paySomeone:
            try savePaySomeone(draft, context: context, table: table)
        case .fee:
            throw EntryWriterError.invalidAmount
        }

        try context.save()
        WidgetSync.publish(from: context)
    }

    static func delete(_ entry: LedgerEntry, context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<LedgerEntry>())) ?? []
        if entry.kind != .fee {
            for fee in all where fee.parentEntryID == entry.id {
                context.delete(fee)
            }
        }
        if let parentID = entry.parentEntryID, entry.kind == .fee {
            // Deleting a fee alone is allowed.
            _ = parentID
        }
        context.delete(entry)
        try? context.save()
        WidgetSync.publish(from: context)
    }

    private static func saveSimple(_ draft: EntryDraft, context: ModelContext, table: [String: Decimal]) throws {
        if draft.kind == .expense, draft.category == nil {
            throw EntryWriterError.missingCategory
        }
        let posted = try postedAmount(for: draft)
        guard let jpy = LedgerMath.jpyAmount(
            originalAmount: draft.originalAmount,
            originalCurrency: draft.originalCurrency,
            accountAmount: posted,
            accountCurrency: draft.account.currencyCode,
            table: table
        ) else { throw EntryWriterError.missingRate }

        context.insert(
            LedgerEntry(
                kind: draft.kind,
                date: draft.date,
                title: draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
                note: draft.note,
                payee: draft.payee,
                accountID: draft.account.id,
                categoryID: draft.category?.id,
                originalAmount: draft.originalAmount,
                originalCurrency: draft.originalCurrency,
                accountAmount: posted,
                accountCurrency: draft.account.currencyCode,
                fxFromCurrency: fxFrom(draft),
                fxToCurrency: fxTo(draft),
                fxRate: fxRate(draft),
                jpyAmount: jpy
            )
        )
    }

    private static func saveOwnTransfer(_ draft: EntryDraft, context: ModelContext, table: [String: Decimal]) throws {
        guard let destination = draft.counterAccount else { throw EntryWriterError.missingDestination }
        guard destination.id != draft.account.id else { throw EntryWriterError.sameAccount }

        let sent = try postedAmount(for: draft)
        let received: Decimal
        if destination.currencyCode == draft.account.currencyCode {
            received = sent
        } else if let override = draft.counterAmountOverride, override > 0 {
            received = Money.round2(override)
        } else if let rate = draft.fxRate, rate > 0 {
            received = Money.convert(sent, rate: rate)
        } else if let quoted = RateTable.quote(from: draft.account.currencyCode, to: destination.currencyCode, table: table) {
            received = Money.convert(sent, rate: quoted)
        } else {
            throw EntryWriterError.missingRate
        }

        let jpy = LedgerMath.jpyAmount(
            originalAmount: draft.originalAmount,
            originalCurrency: draft.originalCurrency,
            accountAmount: sent,
            accountCurrency: draft.account.currencyCode,
            table: table
        ) ?? 0

        let transfer = LedgerEntry(
            kind: .ownTransfer,
            date: draft.date,
            title: draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
            note: draft.note,
            accountID: draft.account.id,
            counterAccountID: destination.id,
            originalAmount: draft.originalAmount,
            originalCurrency: draft.originalCurrency,
            accountAmount: sent,
            accountCurrency: draft.account.currencyCode,
            counterAmount: received,
            counterCurrency: destination.currencyCode,
            fxFromCurrency: draft.account.currencyCode == destination.currencyCode ? nil : draft.account.currencyCode,
            fxToCurrency: draft.account.currencyCode == destination.currencyCode ? nil : destination.currencyCode,
            fxRate: draft.account.currencyCode == destination.currencyCode ? nil : (draft.fxRate ?? RateTable.quote(from: draft.account.currencyCode, to: destination.currencyCode, table: table)),
            jpyAmount: jpy,
            isATM: draft.isATM || destination.type == .cash
        )
        context.insert(transfer)
        try insertFeeIfNeeded(draft, parent: transfer, context: context, table: table)
    }

    private static func savePaySomeone(_ draft: EntryDraft, context: ModelContext, table: [String: Decimal]) throws {
        guard draft.category != nil else { throw EntryWriterError.missingCategory }
        guard !draft.payee.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw EntryWriterError.missingPayee
        }
        let posted = try postedAmount(for: draft)
        guard let jpy = LedgerMath.jpyAmount(
            originalAmount: draft.originalAmount,
            originalCurrency: draft.originalCurrency,
            accountAmount: posted,
            accountCurrency: draft.account.currencyCode,
            table: table
        ) else { throw EntryWriterError.missingRate }

        let payment = LedgerEntry(
            kind: .paySomeone,
            date: draft.date,
            title: draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
            note: draft.note,
            payee: draft.payee.trimmingCharacters(in: .whitespacesAndNewlines),
            accountID: draft.account.id,
            categoryID: draft.category?.id,
            originalAmount: draft.originalAmount,
            originalCurrency: draft.originalCurrency,
            accountAmount: posted,
            accountCurrency: draft.account.currencyCode,
            fxFromCurrency: fxFrom(draft),
            fxToCurrency: fxTo(draft),
            fxRate: fxRate(draft),
            jpyAmount: jpy
        )
        context.insert(payment)
        try insertFeeIfNeeded(draft, parent: payment, context: context, table: table)
    }

    private static func insertFeeIfNeeded(
        _ draft: EntryDraft,
        parent: LedgerEntry,
        context: ModelContext,
        table: [String: Decimal]
    ) throws {
        guard draft.includeFee, draft.feeAmount > 0 else { return }
        guard let feeCategory = SeedData.feeCategory(in: context) else {
            throw EntryWriterError.missingFeeCategory
        }
        let feeAmount = Money.round2(draft.feeAmount)
        guard let jpy = Money.toJPY(feeAmount, currency: draft.account.currencyCode, jpyPerUnit: table) else {
            throw EntryWriterError.missingRate
        }
        context.insert(
            LedgerEntry(
                kind: .fee,
                date: draft.date,
                title: parent.isATM ? "ATM fee" : "Transfer fee",
                note: parent.isATM ? "ATM fee" : "Transfer fee",
                payee: draft.payee,
                accountID: draft.account.id,
                categoryID: feeCategory.id,
                originalAmount: feeAmount,
                originalCurrency: draft.account.currencyCode,
                accountAmount: feeAmount,
                accountCurrency: draft.account.currencyCode,
                jpyAmount: jpy,
                parentEntryID: parent.id,
                isATM: parent.isATM
            )
        )
    }

    private static func postedAmount(for draft: EntryDraft) throws -> Decimal {
        if let posted = LedgerMath.postedAmount(
            originalAmount: draft.originalAmount,
            originalCurrency: draft.originalCurrency,
            accountCurrency: draft.account.currencyCode,
            rateFromOriginalToAccount: draft.fxRate
        ) {
            return posted
        }
        throw EntryWriterError.missingRate
    }

    private static func fxFrom(_ draft: EntryDraft) -> String? {
        draft.originalCurrency == draft.account.currencyCode ? nil : draft.originalCurrency
    }

    private static func fxTo(_ draft: EntryDraft) -> String? {
        draft.originalCurrency == draft.account.currencyCode ? nil : draft.account.currencyCode
    }

    private static func fxRate(_ draft: EntryDraft) -> Decimal? {
        draft.originalCurrency == draft.account.currencyCode ? nil : draft.fxRate
    }
}
