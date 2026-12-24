import SwiftData
import SwiftUI

struct MoreView: View {
    var body: some View {
        NavigationStack {
            List {
                NavigationLink("Accounts") { AccountsView() }
                    .listRowBackground(Theme.card)
                NavigationLink("Categories") { CategoriesView() }
                    .listRowBackground(Theme.card)
                NavigationLink("Exchange rates") { SettingsView() }
                    .listRowBackground(Theme.card)
            }
            .yenifyScreen()
            .navigationTitle("More")
        }
    }
}

struct AccountsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @Query private var entries: [LedgerEntry]
    @State private var showEditor = false
    @State private var editing: Account?

    var body: some View {
        List {
            ForEach(accounts, id: \.id) { account in
                Button {
                    editing = account
                    showEditor = true
                } label: {
                    HStack {
                        Image(systemName: account.type.symbol)
                            .foregroundStyle(Theme.accent)
                        VStack(alignment: .leading) {
                            Text(account.name)
                                .foregroundStyle(Theme.ink)
                            Text("\(account.type.title) · \(account.currencyCode)\(account.isArchived ? " · Archived" : "")")
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(Money.format(LedgerMath.balance(for: account, entries: entries), currency: account.currencyCode))
                                .foregroundStyle(Theme.ink)
                                .monospacedDigit()
                            Text("Remaining")
                                .font(.caption2)
                                .foregroundStyle(Theme.muted)
                        }
                    }
                }
            }
            .listRowBackground(Theme.card)
        }
        .yenifyScreen()
        .navigationTitle("Accounts")
        .toolbar {
            Button {
                editing = nil
                showEditor = true
            } label: {
                Image(systemName: "plus")
            }
        }
        .sheet(isPresented: $showEditor) {
            NavigationStack {
                AccountEditor(account: editing)
            }
        }
    }
}

struct AccountEditor: View {
    var account: Account?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var accounts: [Account]

    @State private var name = ""
    @State private var type: AccountType = .bank
    @State private var currency = Money.homeCurrency
    @State private var openingText = "0.00"
    @State private var archived = false

    var body: some View {
        Form {
            TextField("Name", text: $name)
            Picker("Type", selection: $type) {
                ForEach(AccountType.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            Picker("Currency", selection: $currency) {
                ForEach(Money.supportedCurrencies, id: \.self) { code in
                    Text(code).tag(code)
                }
            }
            TextField("Opening balance", text: $openingText)
                .keyboardType(.decimalPad)
            if account != nil {
                Toggle("Archived", isOn: $archived)
            }
        }
        .yenifyScreen()
        .listRowBackground(Theme.card)
        .navigationTitle(account == nil ? "New account" : "Edit account")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .onAppear {
            if let account {
                name = account.name
                type = account.type
                currency = account.currencyCode
                openingText = Money.format(account.openingBalance)
                archived = account.isArchived
            }
        }
    }

    private func save() {
        let opening = Money.parse(openingText) ?? 0
        if let account {
            account.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
            account.type = type
            account.currencyCode = currency
            account.openingBalance = Money.round2(opening)
            account.isArchived = archived
        } else {
            context.insert(
                Account(
                    name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                    type: type,
                    currencyCode: currency,
                    openingBalance: opening,
                    sortOrder: accounts.count
                )
            )
        }
        try? context.save()
        WidgetSync.publish(from: context)
        dismiss()
    }
}

struct CategoriesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @State private var newName = ""

    var body: some View {
        List {
            Section {
                HStack {
                    TextField("New category", text: $newName)
                    Button("Add") { add() }
                        .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .listRowBackground(Theme.card)
            ForEach(categories, id: \.id) { category in
                HStack {
                    Text(category.name)
                    Spacer()
                    if category.isFeeCategory {
                        Text("Fees")
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                    }
                    Toggle("Archived", isOn: Binding(
                        get: { category.isArchived },
                        set: {
                            category.isArchived = $0
                            try? context.save()
                            WidgetSync.publish(from: context)
                        }
                    ))
                    .labelsHidden()
                    .disabled(category.isFeeCategory)
                }
            }
            .listRowBackground(Theme.card)
        }
        .yenifyScreen()
        .navigationTitle("Categories")
    }

    private func add() {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        context.insert(Category(name: name, sortOrder: categories.count))
        try? context.save()
        WidgetSync.publish(from: context)
        newName = ""
    }
}

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \FXRate.currencyCode) private var rates: [FXRate]
    @State private var drafts: [String: String] = [:]

    var body: some View {
        List {
            Section {
                Text("Home currency is JPY. Enter how many yen equal 1 unit of each currency.")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            }
            .listRowBackground(Theme.card)
            Section("Rates versus JPY") {
                ForEach(rates, id: \.currencyCode) { rate in
                    HStack {
                        Text("1 \(rate.currencyCode)")
                        Spacer()
                        TextField("0.00", text: binding(for: rate.currencyCode))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 120)
                        Text("JPY")
                            .foregroundStyle(Theme.muted)
                    }
                }
            }
            .listRowBackground(Theme.card)
            Section {
                Button("Save rates") { save() }
            }
            .listRowBackground(Theme.card)
        }
        .yenifyScreen()
        .navigationTitle("Exchange rates")
        .onAppear {
            RateTable.ensureDefaults(in: context)
            try? context.save()
            for rate in rates {
                drafts[rate.currencyCode] = NSDecimalNumber(decimal: rate.jpyPerUnit).stringValue
            }
        }
    }

    private func binding(for code: String) -> Binding<String> {
        Binding(
            get: { drafts[code] ?? "" },
            set: { drafts[code] = $0 }
        )
    }

    private func save() {
        for rate in rates {
            if let value = Money.parse(drafts[rate.currencyCode] ?? ""), value > 0 {
                rate.jpyPerUnit = value
                rate.updatedAt = Date()
            }
        }
        try? context.save()
        WidgetSync.publish(from: context)
    }
}
