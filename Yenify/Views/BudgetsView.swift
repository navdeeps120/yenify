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
                    HStack {
                        Button {
                            shiftMonth(-1)
                        } label: {
                            Image(systemName: "chevron.left")
                        }
                        Spacer()
                        VStack(spacing: 2) {
                            Text(monthTitle)
                                .font(.headline)
                            Text("Monthly budget")
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        Button {
                            shiftMonth(1)
                        } label: {
                            Image(systemName: "chevron.right")
                        }
                    }
                    Picker("Month", selection: monthBinding) {
                        ForEach(1...12, id: \.self) { value in
                            Text(monthName(value)).tag(value)
                        }
                    }
                    Picker("Year", selection: yearBinding) {
                        ForEach(yearChoices, id: \.self) { value in
                            Text(String(value)).tag(value)
                        }
                    }
                    HStack {
                        Text("Spent this month")
                        Spacer()
                        Text(Money.formatJPY(LedgerMath.monthSpendJPY(entries: entries, year: year, month: month)))
                            .monospacedDigit()
                    }
                    HStack {
                        Text("Budgeted this month")
                        Spacer()
                        Text(Money.formatJPY(totalBudget))
                            .monospacedDigit()
                    }
                    Button("Copy previous month") { copyPreviousMonth() }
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

                Section("Category budgets for \(monthTitle)") {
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
            .keyboardDoneBar(isVisible: focusedField != nil) {
                focusedField = nil
            }
            .navigationTitle("Budgets")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        focusedField = nil
                        save()
                    }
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

    private var monthTitle: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: monthDate)
    }

    private var yearChoices: [Int] {
        let current = Calendar.current.component(.year, from: Date())
        return Array((current - 3)...(current + 2))
    }

    private var monthBinding: Binding<Int> {
        Binding(
            get: { month },
            set: { newMonth in
                monthDate = Calendar.current.date(from: DateComponents(year: year, month: newMonth, day: 1)) ?? monthDate
            }
        )
    }

    private var yearBinding: Binding<Int> {
        Binding(
            get: { year },
            set: { newYear in
                monthDate = Calendar.current.date(from: DateComponents(year: newYear, month: month, day: 1)) ?? monthDate
            }
        )
    }

    private func monthName(_ value: Int) -> String {
        DateFormatter().monthSymbols[value - 1]
    }

    private func shiftMonth(_ delta: Int) {
        monthDate = Calendar.current.date(byAdding: .month, value: delta, to: monthDate) ?? monthDate
    }

    private func copyPreviousMonth() {
        guard let previous = Calendar.current.date(byAdding: .month, value: -1, to: monthDate) else { return }
        let previousYear = Calendar.current.component(.year, from: previous)
        let previousMonth = Calendar.current.component(.month, from: previous)
        for category in liveCategories {
            let amount = budgets.first(where: {
                $0.categoryID == category.id && $0.year == previousYear && $0.month == previousMonth
            })?.amountJPY ?? 0
            drafts[category.id] = amount == 0 ? "" : Money.format(amount)
        }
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
