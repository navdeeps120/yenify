import SwiftData
import SwiftUI

struct HistoryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @Query(sort: \Category.sortOrder) private var categories: [Category]

    @State private var kindFilter: EntryKind?
    @State private var accountFilter: UUID?
    @State private var categoryFilter: UUID?
    @State private var editing: LedgerEntry?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Type", selection: $kindFilter) {
                        Text("All types").tag(Optional<EntryKind>.none)
                        ForEach(EntryKind.allCases) { kind in
                            Text(kind.title).tag(Optional(kind))
                        }
                    }
                    Picker("Account", selection: $accountFilter) {
                        Text("All accounts").tag(Optional<UUID>.none)
                        ForEach(accounts, id: \.id) { account in
                            Text(account.name).tag(Optional(account.id))
                        }
                    }
                    Picker("Category", selection: $categoryFilter) {
                        Text("All categories").tag(Optional<UUID>.none)
                        ForEach(categories, id: \.id) { category in
                            Text(category.name).tag(Optional(category.id))
                        }
                    }
                }
                .listRowBackground(Theme.card)

                Section {
                    if filtered.isEmpty {
                        Text("No matching transactions.")
                            .foregroundStyle(Theme.muted)
                    }
                    ForEach(filtered, id: \.id) { entry in
                        Button {
                            if entry.kind != .fee {
                                editing = entry
                            }
                        } label: {
                            EntryRow(entry: entry, accounts: accounts, categories: categories)
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete(perform: delete)
                }
                .listRowBackground(Theme.card)
            }
            .yenifyScreen()
            .navigationTitle("History")
            .sheet(isPresented: Binding(
                get: { editing != nil },
                set: { if !$0 { editing = nil } }
            )) {
                if let editing {
                    AddEntryView(editing: editing)
                }
            }
        }
    }

    private var filtered: [LedgerEntry] {
        entries.filter { entry in
            if let kindFilter, entry.kind != kindFilter { return false }
            if let accountFilter, entry.accountID != accountFilter && entry.counterAccountID != accountFilter {
                return false
            }
            if let categoryFilter, entry.categoryID != categoryFilter { return false }
            return true
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            EntryWriter.delete(filtered[index], context: context)
        }
    }
}
