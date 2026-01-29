import Foundation
import SwiftData

enum NovaLogic {

    static func activeAccount(accounts: [NovaAccount], activeId: UUID?) -> NovaAccount? {
        guard !accounts.isEmpty else { return nil }
        if let id = activeId, let found = accounts.first(where: { $0.id == id }) { return found }
        return accounts.first
    }

    static func trades(for accountId: UUID, all: [NovaTrade]) -> [NovaTrade] {
        all.filter { $0.accountId == accountId }
    }

    static func plans(for accountId: UUID, all: [NovaTradePlan]) -> [NovaTradePlan] {
        all.filter { $0.accountId == accountId }
    }

    static func challenges(for accountId: UUID, all: [NovaChallenge]) -> [NovaChallenge] {
        all.filter { $0.accountId == accountId }
    }

    static func activeChallenge(for accountId: UUID, all: [NovaChallenge]) -> NovaChallenge? {
        challenges(for: accountId, all: all)
            .first(where: { $0.isActive && $0.completedAt == nil })
    }

    static func balance(account: NovaAccount, trades: [NovaTrade]) -> Double {
        let sum = trades.filter { $0.accountId == account.id }.reduce(0) { $0 + $1.pnl }
        return account.startingBalance + sum
    }

    static func todaysPnL(trades: [NovaTrade], accountId: UUID) -> Double {
        let today = Calendar.current.startOfDay(for: Date())
        return trades
            .filter { $0.accountId == accountId && Calendar.current.startOfDay(for: $0.date) == today }
            .reduce(0) { $0 + $1.pnl }
    }

    static func pnl(forDay day: Date, trades: [NovaTrade], accountId: UUID) -> Double {
        let start = Calendar.current.startOfDay(for: day)
        return trades
            .filter { $0.accountId == accountId && Calendar.current.startOfDay(for: $0.date) == start }
            .reduce(0) { $0 + $1.pnl }
    }

    static func trades(forDay day: Date, trades: [NovaTrade], accountId: UUID) -> [NovaTrade] {
        let start = Calendar.current.startOfDay(for: day)
        return trades.filter { $0.accountId == accountId && Calendar.current.startOfDay(for: $0.date) == start }
            .sorted(by: { $0.date > $1.date })
    }

    static func dailySeries(lastDays: Int, trades: [NovaTrade], accountId: UUID) -> [(day: Date, pnl: Double)] {
        let cal = Calendar.current
        let end = cal.startOfDay(for: Date())
        let start = cal.date(byAdding: .day, value: -(lastDays - 1), to: end) ?? end
        return (0..<lastDays).compactMap { i in
            guard let d = cal.date(byAdding: .day, value: i, to: start) else { return nil }
            return (d, pnl(forDay: d, trades: trades, accountId: accountId))
        }
    }

    static func dailySeries(forYear year: Int, trades: [NovaTrade], accountId: UUID) -> [(day: Date, pnl: Double)] {
        let cal = Calendar.current
        guard
            let start = cal.date(from: DateComponents(year: year, month: 1, day: 1)),
            let end = cal.date(from: DateComponents(year: year + 1, month: 1, day: 1))
        else { return [] }

        let days = cal.dateComponents([.day], from: start, to: end).day ?? 0
        return (0..<days).compactMap { i in
            guard let d = cal.date(byAdding: .day, value: i, to: start) else { return nil }
            return (d, pnl(forDay: d, trades: trades, accountId: accountId))
        }
    }

    struct PriceBin: Identifiable {
        var id = UUID()
        var label: String
        var pnl: Double
    }

    static func pnlByPriceBins(trades: [NovaTrade], accountId: UUID) -> [PriceBin] {
        let accTrades = trades.filter { $0.accountId == accountId }
        let bins: [(String, ClosedRange<Double>)] = [
            ("$20-$49", 20...49.999),
            ("$50-$99", 50...99.999),
            ("$100-$199", 100...199.999),
            ("$200-$499", 200...499.999),
            ("$500+", 500...10_000_000)
        ]
        var sums: [String: Double] = [:]
        for (label, _) in bins { sums[label] = 0 }

        for t in accTrades {
            guard let p = t.pricePaid else { continue }
            for (label, r) in bins where r.contains(p) {
                sums[label, default: 0] += t.pnl
                break
            }
        }

        let ordered = ["$500+", "$200-$499", "$100-$199", "$50-$99", "$20-$49"]
        return ordered.map { PriceBin(label: $0, pnl: sums[$0, default: 0]) }
    }

    static func availableYears(trades: [NovaTrade], accountId: UUID) -> [Int] {
        let cal = Calendar.current
        let years = Set(trades.filter { $0.accountId == accountId }.map { cal.component(.year, from: $0.date) })
        let current = cal.component(.year, from: Date())
        return Array(years.union([current])).sorted(by: >)
    }
}

enum ChallengeEngine {

    /// Call after a trade is saved so Path auto-advances like your old logic.
    static func checkAutoAdvance(context: ModelContext, accountId: UUID) {
        do {
            let accounts = try context.fetch(FetchDescriptor<NovaAccount>())
            let challenges = try context.fetch(FetchDescriptor<NovaChallenge>())
            let trades = try context.fetch(FetchDescriptor<NovaTrade>())

            guard let acc = accounts.first(where: { $0.id == accountId }) else { return }
            guard let active = challenges.first(where: { $0.accountId == accountId && $0.isActive && $0.completedAt == nil }) else { return }

            let bal = NovaLogic.balance(account: acc, trades: trades)
            guard bal >= active.targetBalance else { return }

            active.completedAt = Date()
            active.isActive = false

            let allForAcc = challenges.filter { $0.accountId == accountId }
            let nextNumber = allForAcc.count + 1
            let nextTarget = max(active.targetBalance * 2, active.targetBalance + 100_000)

            let next = NovaChallenge(
                accountId: accountId,
                title: "Challenge #\(nextNumber)",
                targetBalance: nextTarget,
                dailyRate: active.dailyRate,
                isActive: true
            )
            context.insert(next)
            try context.save()
        } catch {
            print("AutoAdvance error: \(error)")
        }
    }
}
