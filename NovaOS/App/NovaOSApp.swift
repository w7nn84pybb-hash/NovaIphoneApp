import SwiftUI
import SwiftData

@main
struct NovaOSApp: App {
    let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(
                for: NovaAccount.self,
                    NovaTrade.self,
                    NovaTradePlan.self,
                    NovaChallenge.self
            )
        } catch {
            fatalError("SwiftData container failed: \(error)")
        }

        NovaSeeder.seedIfNeeded(context: container.mainContext)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .modelContainer(container)
        }
    }
}

enum NovaSeeder {
    static func seedIfNeeded(context: ModelContext) {
        let fd = FetchDescriptor<NovaAccount>()
        let count = (try? context.fetchCount(fd)) ?? 0
        guard count == 0 else { return }

        let main = NovaAccount(name: "Main", startingBalance: 5000, dailyGoalRate: 0.05)
        context.insert(main)

        let ch = NovaChallenge(
            accountId: main.id,
            title: "Path to 1M",
            targetBalance: 1_000_000,
            dailyRate: 0.05,
            isActive: true
        )
        context.insert(ch)

        do { try context.save() } catch { print("Seed save error: \(error)") }
    }
}
