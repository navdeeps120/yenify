import AppIntents
import SwiftUI
import WidgetKit

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: Date(), snapshot: .empty)
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(SnapshotEntry(date: Date(), snapshot: AppGroupStore.loadSnapshot()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let entry = SnapshotEntry(date: Date(), snapshot: AppGroupStore.loadSnapshot())
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(15 * 60))))
    }
}

struct AddExpenseIntent: AppIntent {
    static var title: LocalizedStringResource = "Add Expense"
    static var openAppWhenRun = true

    @Parameter(title: "Amount")
    var amount: String

    @Parameter(title: "Account ID")
    var accountID: String

    @Parameter(title: "Category ID")
    var categoryID: String

    @Parameter(title: "Currency")
    var currency: String

    init() {
        amount = ""
        accountID = ""
        categoryID = ""
        currency = "JPY"
    }

    init(amount: String, accountID: String, categoryID: String, currency: String) {
        self.amount = amount
        self.accountID = accountID
        self.categoryID = categoryID
        self.currency = currency
    }

    func perform() async throws -> some IntentResult {
        if let value = Money.parse(amount), value > 0, !accountID.isEmpty, !categoryID.isEmpty {
            AppGroupStore.enqueuePendingExpense(
                PendingWidgetExpense(
                    id: UUID(),
                    amount: amount,
                    currency: currency,
                    accountID: accountID,
                    categoryID: categoryID,
                    createdAt: Date()
                )
            )
        }
        return .result()
    }
}

struct YenifyWidgetView: View {
    var entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Yenify")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color(red: 0.690, green: 0.635, blue: 0.580))
            Text("\(entry.snapshot.monthSpendJPY) JPY")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color(red: 0.965, green: 0.945, blue: 0.918))
            Text("Left \(entry.snapshot.budgetRemainingJPY) JPY")
                .font(.caption)
                .foregroundStyle(Color(red: 0.690, green: 0.635, blue: 0.580))

            if family != .systemSmall {
                Text("Total \(entry.snapshot.totalJPY) JPY")
                    .font(.caption)
                    .foregroundStyle(Color(red: 0.965, green: 0.945, blue: 0.918))
            }

            Spacer(minLength: 0)

            if let account = entry.snapshot.accounts.first,
               let category = entry.snapshot.categories.first {
                HStack {
                    quickButton("1000", account: account, category: category)
                    if family != .systemSmall {
                        quickButton("3000", account: account, category: category)
                        quickButton("5000", account: account, category: category)
                    }
                }
            }

            Link(destination: URL(string: "yenify://add")!) {
                Text("Add expense")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color(red: 0.910, green: 0.420, blue: 0.310))
            }
        }
        .padding(4)
        .containerBackground(for: .widget) {
            Color(red: 0.071, green: 0.063, blue: 0.055)
        }
    }

    private func quickButton(_ amount: String, account: WidgetAccountOption, category: WidgetCategoryOption) -> some View {
        Button(intent: AddExpenseIntent(
            amount: amount,
            accountID: account.id,
            categoryID: category.id,
            currency: account.currency
        )) {
            Text(amount)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Color(red: 0.965, green: 0.945, blue: 0.918))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(red: 0.145, green: 0.125, blue: 0.110))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct YenifyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "YenifyWidget", provider: SnapshotProvider()) { entry in
            YenifyWidgetView(entry: entry)
        }
        .configurationDisplayName("Yenify")
        .description("See this month’s spending and add an expense.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct YenifyWidgetBundle: WidgetBundle {
    var body: some Widget {
        YenifyWidget()
    }
}
