import Foundation

enum LedgerMath {
    static func balance(for account: Account, entries: [LedgerEntry]) -> Decimal {
        var total = account.openingBalance
        for entry in entries {
            total += delta(for: account, entry: entry)
        }
        return Money.round2(total)
    }

    static func delta(for account: Account, entry: LedgerEntry) -> Decimal {
        switch entry.kind {
        case .income:
            return entry.accountID == account.id ? entry.accountAmount : 0
        case .expense, .paySomeone, .fee:
            return entry.accountID == account.id ? -entry.accountAmount : 0
        case .ownTransfer:
            if entry.accountID == account.id {
                return -entry.accountAmount
            }
            if entry.counterAccountID == account.id {
                return entry.counterAmount ?? 0
            }
            return 0
        }
    }

    static func jpyNetWorth(accounts: [Account], entries: [LedgerEntry], table: [String: Decimal]) -> Decimal {
        var total: Decimal = 0
        for account in accounts where !account.isArchived {
            let native = balance(for: account, entries: entries)
            if let jpy = Money.toJPY(native, currency: account.currencyCode, jpyPerUnit: table) {
                total += jpy
            }
        }
        return Money.round2(total)
    }

    static func monthSpendJPY(entries: [LedgerEntry], year: Int, month: Int, calendar: Calendar = .current) -> Decimal {
        let spend = entries.filter { entry in
            guard entry.kind.isSpending else { return false }
            let comps = calendar.dateComponents([.year, .month], from: entry.date)
            return comps.year == year && comps.month == month
        }
        .reduce(Decimal(0)) { $0 + $1.jpyAmount }
        return Money.round2(spend)
    }

    static func monthSpendJPY(
        entries: [LedgerEntry],
        categoryID: UUID,
        year: Int,
        month: Int,
        calendar: Calendar = .current
    ) -> Decimal {
        let spend = entries.filter { entry in
            guard entry.kind.isSpending, entry.categoryID == categoryID else { return false }
            let comps = calendar.dateComponents([.year, .month], from: entry.date)
            return comps.year == year && comps.month == month
        }
        .reduce(Decimal(0)) { $0 + $1.jpyAmount }
        return Money.round2(spend)
    }

    static func postedAmount(
        originalAmount: Decimal,
        originalCurrency: String,
        accountCurrency: String,
        rateFromOriginalToAccount: Decimal?
    ) -> Decimal? {
        if originalCurrency == accountCurrency {
            return Money.round2(originalAmount)
        }
        guard let rate = rateFromOriginalToAccount, rate > 0 else { return nil }
        return Money.convert(originalAmount, rate: rate)
    }

    static func jpyAmount(
        originalAmount: Decimal,
        originalCurrency: String,
        accountAmount: Decimal,
        accountCurrency: String,
        table: [String: Decimal]
    ) -> Decimal? {
        if originalCurrency == Money.homeCurrency {
            return Money.round2(originalAmount)
        }
        if accountCurrency == Money.homeCurrency {
            return Money.round2(accountAmount)
        }
        return Money.toJPY(originalAmount, currency: originalCurrency, jpyPerUnit: table)
            ?? Money.toJPY(accountAmount, currency: accountCurrency, jpyPerUnit: table)
    }
}
