import SwiftData
import SwiftUI

@main
struct YenifyApp: App {
    private let container: ModelContainer

    init() {
        let schema = Schema([
            Account.self,
            Category.self,
            LedgerEntry.self,
            Budget.self,
            FXRate.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            container = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
        }
        .modelContainer(container)
    }
}
