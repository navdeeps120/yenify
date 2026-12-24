import Foundation
import SwiftData
import WidgetKit

enum WidgetSync {
    static func publish(from context: ModelContext) {
        let accounts = ((try? context.fetch(FetchDescriptor<Account>())) ?? [])
            .filter { !$0.isArchived }
            .sorted { $0.sortOrder < $1.sortOrder }
        let categories = ((try? context.fetch(FetchDescriptor<Category>())) ?? [])
            .filter { !$0.isArchived && !$0.isFeeCategory }
            .sorted { $0.sortOrder < $1.sortOrder }
        let entries = (try? context.fetch(FetchDescriptor<LedgerEntry>())) ?? []
        let rates = (try? context.fetch(FetchDescriptor<FXRate>())) ?? []
        let budgets = (try? context.fetch(FetchDescriptor<Budget>())) ?? []
        let table = RateTable.dictionary(from: rates)

        let now = Date()
        let calendar = Calendar.current
        let year = calendar.component(.year, from: now)
        let month = calendar.component(.month, from: now)
        let spend = LedgerMath.monthSpendJPY(entries: entries, year: year, month: month)
        let budgetTotal = budgets
            .filter { $0.year == year && $0.month == month }
            .reduce(Decimal(0)) { $0 + $1.amountJPY }
        let remaining = Money.round2(budgetTotal - spend)
        let netWorth = LedgerMath.jpyNetWorth(accounts: accounts, entries: entries, table: table)

        let snapshot = WidgetSnapshot(
            monthSpendJPY: Money.format(spend),
            budgetRemainingJPY: Money.format(remaining),
            totalJPY: Money.format(netWorth),
            accounts: accounts.map {
                WidgetAccountOption(id: $0.id.uuidString, name: $0.name, currency: $0.currencyCode)
            },
            categories: categories.map {
                WidgetCategoryOption(id: $0.id.uuidString, name: $0.name)
            },
            updatedAt: now
        )
        AppGroupStore.saveSnapshot(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func importPendingExpenses(into context: ModelContext) {
        let pending = AppGroupStore.loadPendingExpenses()
        guard !pending.isEmpty else { return }

        let accounts = (try? context.fetch(FetchDescriptor<Account>())) ?? []
        let categories = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        let rates = (try? context.fetch(FetchDescriptor<FXRate>())) ?? []
        let table = RateTable.dictionary(from: rates)

        for item in pending {
            guard let amount = Money.parse(item.amount), amount > 0,
                  let accountUUID = UUID(uuidString: item.accountID),
                  let categoryUUID = UUID(uuidString: item.categoryID),
                  let account = accounts.first(where: { $0.id == accountUUID }),
                  categories.contains(where: { $0.id == categoryUUID }) else {
                continue
            }

            let originalCurrency = item.currency.isEmpty ? account.currencyCode : item.currency
            let rate = RateTable.quote(from: originalCurrency, to: account.currencyCode, table: table)
            guard let posted = LedgerMath.postedAmount(
                originalAmount: amount,
                originalCurrency: originalCurrency,
                accountCurrency: account.currencyCode,
                rateFromOriginalToAccount: rate
            ),
            let jpy = LedgerMath.jpyAmount(
                originalAmount: amount,
                originalCurrency: originalCurrency,
                accountAmount: posted,
                accountCurrency: account.currencyCode,
                table: table
            ) else {
                continue
            }

            let entry = LedgerEntry(
                kind: .expense,
                date: item.createdAt,
                title: "Widget expense",
                note: "Added from widget",
                accountID: account.id,
                categoryID: categoryUUID,
                originalAmount: amount,
                originalCurrency: originalCurrency,
                accountAmount: posted,
                accountCurrency: account.currencyCode,
                fxFromCurrency: originalCurrency == account.currencyCode ? nil : originalCurrency,
                fxToCurrency: originalCurrency == account.currencyCode ? nil : account.currencyCode,
                fxRate: originalCurrency == account.currencyCode ? nil : rate,
                jpyAmount: jpy
            )
            context.insert(entry)
        }

        AppGroupStore.savePendingExpenses([])
        try? context.save()
    }
}
