import SwiftData
import SwiftUI

struct BudgetsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @Query private var budgets: [Budget]
    @Query private var entries: [LedgerEntry]

    @State private var monthDate = Date()
    @State private var drafts: [UUID: String] = [:]
    @State private var newCategoryName = ""
    @State private var categoryMessage: String?
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case newCategory
        case budget(UUID)
    }

    private var year: Int { Calendar.current.component(.year, from: monthDate) }
    private var month: Int { Calendar.current.component(.month, from: monthDate) }
    private var liveCategories: [Category] { categories.filter { !$0.isArchived } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    DatePicker("Month", selection: $monthDate, displayedComponents: .date)
                    HStack {
                        Text("Spent")
                        Spacer()
                        Text(Money.formatJPY(LedgerMath.monthSpendJPY(entries: entries, year: year, month: month)))
                            .monospacedDigit()
                    }
                    HStack {
                        Text("Budgeted")
                        Spacer()
                        Text(Money.formatJPY(totalBudget))
                            .monospacedDigit()
                    }
                }
                .listRowBackground(Theme.card)

                Section("Add category") {
                    HStack {
                        TextField("New category name", text: $newCategoryName)
                            .focused($focusedField, equals: .newCategory)
                            .submitLabel(.done)
                            .onSubmit(addCategory)
                        Button("Add") { addCategory() }
                            .disabled(trimmedNewCategory.isEmpty)
                    }
                    if let categoryMessage {
                        Text(categoryMessage)
                            .font(.caption)
                            .foregroundStyle(Theme.accent)
                    }
                }
                .listRowBackground(Theme.card)

                Section("Category budgets in JPY") {
                    ForEach(liveCategories, id: \.id) { category in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(category.name)
                                Spacer()
                                Text(Money.formatJPY(spent(for: category)))
                                    .foregroundStyle(Theme.muted)
                                    .monospacedDigit()
                            }
                            TextField("0.00", text: binding(for: category))
                                .keyboardType(.decimalPad)
                                .focused($focusedField, equals: .budget(category.id))
                            ProgressView(value: progress(for: category))
                                .tint(spent(for: category) > budgetAmount(for: category) && budgetAmount(for: category) > 0 ? Theme.accent : Theme.good)
                            Text(remainingText(for: category))
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listRowBackground(Theme.card)

                Section {
                    Button("Save budgets") {
                        focusedField = nil
                        save()
                    }
                }
                .listRowBackground(Theme.card)
            }
            .yenifyScreen()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Budgets")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        focusedField = nil
                        save()
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focusedField = nil }
                }
            }
            .onAppear(perform: loadDrafts)
            .onChange(of: monthDate) { _, _ in
                focusedField = nil
                loadDrafts()
            }
            .onChange(of: categories.count) { _, _ in
                mergeDraftsForNewCategories()
            }
        }
    }

    private var trimmedNewCategory: String {
        newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var totalBudget: Decimal {
        liveCategories.reduce(0) { $0 + budgetAmount(for: $1) }
    }

    private func spent(for category: Category) -> Decimal {
        LedgerMath.monthSpendJPY(entries: entries, categoryID: category.id, year: year, month: month)
    }

    private func budgetAmount(for category: Category) -> Decimal {
        if let draft = drafts[category.id], let value = Money.parse(draft) {
            return value
        }
        return budgets.first(where: { $0.categoryID == category.id && $0.year == year && $0.month == month })?.amountJPY ?? 0
    }

    private func progress(for category: Category) -> Double {
        let budget = budgetAmount(for: category)
        guard budget > 0 else { return 0 }
        return min(max(NSDecimalNumber(decimal: spent(for: category) / budget).doubleValue, 0), 1)
    }

    private func remainingText(for category: Category) -> String {
        let left = budgetAmount(for: category) - spent(for: category)
        return "Left \(Money.formatJPY(left))"
    }

    private func binding(for category: Category) -> Binding<String> {
        Binding(
            get: { drafts[category.id] ?? "" },
            set: { drafts[category.id] = $0 }
        )
    }

    private func loadDrafts() {
        var next: [UUID: String] = [:]
        for category in liveCategories {
            let amount = budgets.first(where: { $0.categoryID == category.id && $0.year == year && $0.month == month })?.amountJPY ?? 0
            next[category.id] = amount == 0 ? "" : Money.format(amount)
        }
        drafts = next
    }

    private func mergeDraftsForNewCategories() {
        for category in liveCategories where drafts[category.id] == nil {
            drafts[category.id] = ""
        }
    }

    private func addCategory() {
        let name = trimmedNewCategory
        guard !name.isEmpty else { return }
        if categories.contains(where: { $0.name.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }) {
            categoryMessage = "That category already exists."
            return
        }
        let category = Category(name: name, sortOrder: categories.count)
        context.insert(category)
        try? context.save()
        drafts[category.id] = ""
        newCategoryName = ""
        categoryMessage = nil
        focusedField = .budget(category.id)
        WidgetSync.publish(from: context)
    }

    private func save() {
        for category in liveCategories {
            let amount = Money.parse(drafts[category.id] ?? "") ?? 0
            if let existing = budgets.first(where: { $0.categoryID == category.id && $0.year == year && $0.month == month }) {
                existing.amountJPY = Money.round2(amount)
            } else if amount > 0 {
                context.insert(Budget(categoryID: category.id, year: year, month: month, amountJPY: amount))
            }
        }
        try? context.save()
        WidgetSync.publish(from: context)
    }
}
