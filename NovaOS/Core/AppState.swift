import SwiftUI
import LocalAuthentication
import Combine

@MainActor
final class NovaAppState: ObservableObject {

    @AppStorage("ACTIVE_ACCOUNT_ID") private var activeAccountIDString: String = ""

    // Risk controls
    @AppStorage("DAILY_MAX_LOSS") var dailyMaxLoss: Double = 500.0
    @AppStorage("IS_SHIELD_ENABLED") var isShieldEnabled: Bool = true
    @AppStorage("IRON_DOME_AUTO") var ironDomeAuto: Bool = true
    @AppStorage("IS_IRON_DOME_ACTIVE") var isIronDomeActive: Bool = false
    @AppStorage("IRON_DOME_REASON") var ironDomeReason: String = ""
    @AppStorage("LAST_DOME_RESET") var lastDomeReset: Double = 0

    // Cockpit
    @AppStorage("COCKPIT_LAST_DONE_TS") private var cockpitLastDoneTS: Double = 0

    // UI/system
    @Published var security = SecurityManager()
    @Published var totalZenMinutes: Double = UserDefaults.standard.double(forKey: "zen_mins") {
        didSet { UserDefaults.standard.set(totalZenMinutes, forKey: "zen_mins") }
    }
    @Published var isTiltLocked: Bool = false
    @Published var morningBriefing: String = "System Optimal. ✅\nTargets: SPY, PLTR\nRule: Protect capital."

    var activeAccountID: UUID? { UUID(uuidString: activeAccountIDString) }

    func ensureActiveAccount(accounts: [NovaAccount]) {
        guard let first = accounts.first else { return }
        if let cur = activeAccountID, accounts.contains(where: { $0.id == cur }) { return }
        activeAccountIDString = first.id.uuidString
    }

    func setActiveAccount(_ id: UUID) {
        activeAccountIDString = id.uuidString
        Haptics.play(.light)
    }

    func balance(account: NovaAccount, trades: [NovaTrade]) -> Double {
        let sum = trades.filter { $0.accountId == account.id }.reduce(0) { $0 + $1.pnl }
        return account.startingBalance + sum
    }

    func totalBalanceAllAccounts(accounts: [NovaAccount], trades: [NovaTrade]) -> Double {
        accounts.filter { !$0.isArchived }.reduce(0) { partial, a in
            partial + balance(account: a, trades: trades)
        }
    }

    func todaysPnL(trades: [NovaTrade], accountId: UUID) -> Double {
        let today = Calendar.current.startOfDay(for: Date())
        return trades
            .filter { $0.accountId == accountId && Calendar.current.startOfDay(for: $0.date) == today }
            .reduce(0) { $0 + $1.pnl }
    }

    func pnl(forDay date: Date, trades: [NovaTrade], accountId: UUID) -> Double {
        let start = Calendar.current.startOfDay(for: date)
        return trades
            .filter { $0.accountId == accountId && Calendar.current.startOfDay(for: $0.date) == start }
            .reduce(0) { $0 + $1.pnl }
    }

    func tradesForDay(_ date: Date, trades: [NovaTrade], accountId: UUID) -> [NovaTrade] {
        let start = Calendar.current.startOfDay(for: date)
        return trades.filter { $0.accountId == accountId && Calendar.current.startOfDay(for: $0.date) == start }
    }

    // MARK: Iron Dome daily reset
    func checkDomeReset() {
        let today = Calendar.current.startOfDay(for: Date()).timeIntervalSince1970
        let last = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: lastDomeReset)).timeIntervalSince1970
        if today > last {
            isIronDomeActive = false
            ironDomeReason = ""
            lastDomeReset = today
        }
    }

    func checkIronDomeRules(todaysPnL: Double) {
        guard isShieldEnabled, ironDomeAuto else { return }
        if todaysPnL <= -dailyMaxLoss {
            activateIronDome(reason: "Daily Max Loss Hit (-$\(Int(abs(todaysPnL))))")
        }
    }

    func activateIronDome(reason: String) {
        isIronDomeActive = true
        ironDomeReason = reason
        Haptics.notify(.error)
    }

    func resetIronDomeNow() {
        isIronDomeActive = false
        ironDomeReason = ""
        lastDomeReset = Calendar.current.startOfDay(for: Date()).timeIntervalSince1970
        Haptics.notify(.success)
    }

    // MARK: Cockpit gating (8am CST)
    private var cockpitCalendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Chicago") ?? .current
        c.firstWeekday = 1
        return c
    }

    private func cockpitWindowStart(now: Date = Date()) -> Date {
        let c = cockpitCalendar
        let startOfToday = c.startOfDay(for: now)
        let today8am = c.date(byAdding: .hour, value: 8, to: startOfToday) ?? startOfToday
        if now >= today8am { return today8am }
        return c.date(byAdding: .day, value: -1, to: today8am) ?? today8am
    }

    var needsCockpit: Bool {
        let last = Date(timeIntervalSince1970: cockpitLastDoneTS)
        return last < cockpitWindowStart()
    }

    func markCockpitDoneNow() {
        cockpitLastDoneTS = Date().timeIntervalSince1970
        Haptics.notify(.success)
    }

    // MARK: Zen
    func addZenTime(_ seconds: Double) {
        totalZenMinutes += (seconds / 60.0)
    }
    func triggerTiltLock() { isTiltLocked = true; Haptics.notify(.error) }
    func unlockTilt() { isTiltLocked = false; Haptics.notify(.success) }
}

final class SecurityManager: ObservableObject {
    @Published var isLocked = false

    func authenticate() {
        let context = LAContext()
        var error: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "Unlock Nova OS") { success, _ in
                DispatchQueue.main.async {
                    if success { withAnimation { self.isLocked = false }; Haptics.notify(.success) }
                }
            }
        } else {
            isLocked = false
        }
    }
}
