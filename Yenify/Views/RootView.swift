import SwiftData
import SwiftUI

enum AppTab: Hashable {
    case home
    case history
    case add
    case budgets
    case more
}

struct RootView: View {
    @Environment(\.modelContext) private var context
    @State private var tab: AppTab = .home
    @State private var addKind: EntryKind = .expense

    var body: some View {
        TabView(selection: $tab) {
            HomeView(onAdd: { kind in
                addKind = kind
                tab = .add
            })
            .tabItem { Label("Home", systemImage: "house") }
            .tag(AppTab.home)

            HistoryView()
                .tabItem { Label("History", systemImage: "list.bullet") }
                .tag(AppTab.history)

            AddEntryView(initialKind: addKind)
                .tabItem { Label("Add", systemImage: "plus.circle.fill") }
                .tag(AppTab.add)

            BudgetsView()
                .tabItem { Label("Budgets", systemImage: "chart.pie") }
                .tag(AppTab.budgets)

            MoreView()
                .tabItem { Label("More", systemImage: "ellipsis.circle") }
                .tag(AppTab.more)
        }
        .tint(Theme.accent)
        .preferredColorScheme(.dark)
        .toolbarBackground(Theme.card, for: .tabBar)
        .toolbarColorScheme(.dark, for: .tabBar)
        .onAppear {
            SeedData.bootstrapIfNeeded(in: context)
            WidgetSync.importPendingExpenses(into: context)
            WidgetSync.publish(from: context)
        }
        .onOpenURL { url in
            guard url.scheme == "yenify" else { return }
            if url.host == "add" || url.path.contains("add") {
                addKind = .expense
                tab = .add
            }
        }
    }
}
