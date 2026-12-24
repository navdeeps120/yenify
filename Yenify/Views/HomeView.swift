import SwiftData
import SwiftUI

struct HomeView: View {
    var onAdd: (EntryKind) -> Void

    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    @Query private var rates: [FXRate]
    @Query private var budgets: [Budget]
    @Query(sort: \Category.sortOrder) private var categories: [Category]

    private var table: [String: Decimal] { RateTable.dictionary(from: rates) }
    private var liveAccounts: [Account] { accounts.filter { !$0.isArchived } }

    private var year: Int { Calendar.current.component(.year, from: Date()) }
    private var month: Int { Calendar.current.component(.month, from: Date()) }

    private var monthSpend: Decimal {
        LedgerMath.monthSpendJPY(entries: entries, year: year, month: month)
    }

    private var monthBudget: Decimal {
        budgets.filter { $0.year == year && $0.month == month }
            .reduce(0) { $0 + $1.amountJPY }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    summaryCard
                    quickActions
                    accountsCard
                    recentCard
                }
                .padding(16)
            }
            .yenifyScreen()
            .navigationTitle("Yenify")
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("This month")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
            Text(Money.formatJPY(monthSpend))
                .font(.system(size: 34, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.ink)
            HStack {
                labeled("Budget", Money.formatJPY(monthBudget))
                Spacer()
                labeled("Left", Money.formatJPY(monthBudget - monthSpend))
            }
            ProgressView(value: progress)
                .tint(monthSpend > monthBudget && monthBudget > 0 ? Theme.accent : Theme.good)
            Divider()
            labeled("All accounts", Money.formatJPY(LedgerMath.jpyNetWorth(accounts: liveAccounts, entries: entries, table: table)))
        }
        .yenifyCard()
        .foregroundStyle(Theme.ink)
    }

    private var progress: Double {
        guard monthBudget > 0 else { return 0 }
        let value = NSDecimalNumber(decimal: monthSpend / monthBudget).doubleValue
        return min(max(value, 0), 1)
    }

    private var quickActions: some View {
        HStack(spacing: 10) {
            actionButton("Expense", "minus.circle", .expense)
            actionButton("Transfer", "arrow.left.arrow.right", .ownTransfer)
            actionButton("Pay", "person", .paySomeone)
        }
    }

    private func actionButton(_ title: String, _ symbol: String, _ kind: EntryKind) -> some View {
        Button {
            onAdd(kind)
        } label: {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                Text(title)
                    .font(.caption.weight(.semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Theme.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.ink)
    }

    private var accountsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Accounts")
                .font(.headline)
            Text("Remaining balance after all transactions")
                .font(.caption)
                .foregroundStyle(Theme.muted)
            if liveAccounts.isEmpty {
                Text("Add a bank, card, or cash account.")
                    .foregroundStyle(Theme.muted)
            }
            ForEach(liveAccounts, id: \.id) { account in
                let remaining = LedgerMath.balance(for: account, entries: entries)
                HStack {
                    Image(systemName: account.type.symbol)
                        .foregroundStyle(Theme.accent)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(account.name)
                            .font(.body.weight(.medium))
                        Text("\(account.type.title) · \(account.currencyCode)")
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(Money.format(remaining, currency: account.currencyCode))
                            .font(.body.monospacedDigit().weight(.semibold))
                        Text("Remaining")
                            .font(.caption2)
                            .foregroundStyle(Theme.muted)
                    }
                }
            }
        }
        .yenifyCard()
        .foregroundStyle(Theme.ink)
    }

    private var recentCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent")
                .font(.headline)
            if entries.isEmpty {
                Text("No transactions yet.")
                    .foregroundStyle(Theme.muted)
            }
            ForEach(entries.prefix(6), id: \.id) { entry in
                EntryRow(entry: entry, accounts: accounts, categories: categories)
            }
        }
        .yenifyCard()
        .foregroundStyle(Theme.ink)
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(Theme.muted)
            Text(value)
                .font(.subheadline.monospacedDigit().weight(.semibold))
        }
    }
}

struct EntryRow: View {
    let entry: LedgerEntry
    let accounts: [Account]
    let categories: [Category]

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(Theme.ink)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(amountText)
                    .font(.body.monospacedDigit().weight(.semibold))
                    .foregroundStyle(amountColor)
                if entry.originalCurrency != entry.accountCurrency {
                    Text(Money.format(entry.originalAmount, currency: entry.originalCurrency))
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
            }
        }
    }

    private var title: String {
        entry.displayTitle
    }

    private var subtitle: String {
        let account = accounts.first(where: { $0.id == entry.accountID })?.name ?? "Account"
        let date = entry.date.formatted(date: .abbreviated, time: .omitted)
        let category = categories.first(where: { $0.id == entry.categoryID })?.name
        if let category, entry.kind.isSpending {
            return "\(category) · \(account) · \(date)"
        }
        return "\(entry.kind.title) · \(account) · \(date)"
    }

    private var amountText: String {
        let formatted = Money.format(entry.accountAmount, currency: entry.accountCurrency)
        switch entry.kind {
        case .income:
            return "+\(formatted)"
        case .ownTransfer:
            return formatted
        default:
            return "-\(formatted)"
        }
    }

    private var amountColor: Color {
        switch entry.kind {
        case .income: return Theme.good
        case .ownTransfer: return Theme.transfer
        default: return Theme.ink
        }
    }
}
