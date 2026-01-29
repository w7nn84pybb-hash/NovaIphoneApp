import SwiftUI
import SwiftData
import Charts

struct AuditTabView: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState

    @Query(sort: \NovaAccount.createdAt, order: .reverse) private var accounts: [NovaAccount]
    @Query(sort: \NovaTrade.date, order: .reverse) private var trades: [NovaTrade]
    @Query(sort: \NovaChallenge.createdAt, order: .reverse) private var challenges: [NovaChallenge]

    @State private var showSettings = false
    @State private var showAccounts = false

    var body: some View {
        NavigationStack {
            ZStack {
                theme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 14) {

                        HStack {
                            Text("Audit")
                                .font(.title)
                                .fontWeight(.black)
                                .foregroundColor(theme.textPrimary)
                            Spacer()

                            Button { showAccounts = true } label: {
                                Image(systemName: "person.crop.circle.badge.plus")
                                    .foregroundColor(theme.textPrimary)
                                    .padding(10)
                                    .background(theme.card)
                                    .cornerRadius(14)
                                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.border, lineWidth: 1))
                            }

                            Button { showSettings = true } label: {
                                Image(systemName: "gearshape.fill")
                                    .foregroundColor(theme.textPrimary)
                                    .padding(10)
                                    .background(theme.card)
                                    .cornerRadius(14)
                                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.border, lineWidth: 1))
                            }
                        }
                        .padding(.horizontal)
                        .padding(.top, 10)

                        AccountsStrip(accounts: accounts, trades: trades)
                            .environmentObject(theme)
                            .environmentObject(state)

                        PathCard(accounts: accounts, trades: trades, challenges: challenges)
                            .environmentObject(theme)
                            .environmentObject(state)
                            .padding(.horizontal)

                        TickerPnLCard(trades: trades, accountId: (NovaLogic.activeAccount(accounts: accounts.filter { !$0.isArchived }, activeId: state.activeAccountID)?.id ?? UUID()))
                            .environmentObject(theme)
                            .padding(.horizontal)

                        Spacer(minLength: 20)
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
                    .environmentObject(theme)
                    .environmentObject(state)
            }
            .sheet(isPresented: $showAccounts) {
                AccountsManagerView()
                    .environmentObject(theme)
                    .environmentObject(state)
            }
            .onAppear {
                state.ensureActiveAccount(accounts: accounts.filter { !$0.isArchived })
            }
        }
    }
}

// MARK: - Settings

struct SettingsView: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Appearance")
                            .font(.caption).bold()
                            .foregroundColor(theme.textSecondary)

                        Toggle(isOn: $theme.darkMode) {
                            Text("Dark Mode")
                                .foregroundColor(theme.textPrimary)
                                .fontWeight(.bold)
                        }
                        .tint(.novaGreen)
                    }
                    .padding()
                    .modifier(GlossyCard())

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Risk Controls")
                            .font(.caption).bold()
                            .foregroundColor(theme.textSecondary)

                        Toggle(isOn: $state.isShieldEnabled) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Shield Enabled")
                                    .foregroundColor(theme.textPrimary)
                                    .fontWeight(.bold)
                                Text("If ON, blocks Add/Edit when Iron Dome is active.")
                                    .font(.caption)
                                    .foregroundColor(theme.textSecondary)
                            }
                        }
                        .tint(.novaGreen)

                        Toggle(isOn: $state.ironDomeAuto) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Iron Dome Auto-Activate")
                                    .foregroundColor(theme.textPrimary)
                                    .fontWeight(.bold)
                                Text("Auto turns ON when Daily Max Loss is hit.")
                                    .font(.caption)
                                    .foregroundColor(theme.textSecondary)
                            }
                        }
                        .tint(.novaGreen)

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Daily Max Loss: \(money(state.dailyMaxLoss))")
                                .foregroundColor(theme.textPrimary)
                                .fontWeight(.bold)
                            Slider(value: $state.dailyMaxLoss, in: 50...5000, step: 50)
                                .tint(.novaGreen)
                        }

                        if state.isIronDomeActive {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Iron Dome is ACTIVE")
                                    .fontWeight(.black)
                                    .foregroundColor(.novaRed)
                                Text(state.ironDomeReason.isEmpty ? "—" : state.ironDomeReason)
                                    .font(.caption)
                                    .foregroundColor(theme.textSecondary)

                                Button {
                                    state.resetIronDomeNow()
                                } label: {
                                    Text("Reset Iron Dome (Today)")
                                        .fontWeight(.black)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .background(Color.novaGreen)
                                        .foregroundColor(.white)
                                        .cornerRadius(14)
                                }
                                .padding(.top, 6)
                            }
                        }
                    }
                    .padding()
                    .modifier(GlossyCard())
                }
                .padding()
            }
            .background(theme.background.ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
    }
}

// MARK: - Accounts Manager (ONLY place for Add/Edit accounts ✅)

struct AccountsManagerView: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \NovaAccount.createdAt, order: .reverse) private var accounts: [NovaAccount]

    @State private var showAdd = false
    @State private var editAccount: NovaAccount? = nil

    var body: some View {
        NavigationStack {
            ZStack {
                theme.background.ignoresSafeArea()

                List {
                    Section("Accounts") {
                        ForEach(accounts) { a in
                            Button {
                                editAccount = a
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(a.name).fontWeight(.bold)
                                        Text("Start: \(money(a.startingBalance))  •  Goal: \(Int(a.dailyGoalRate*100))%")
                                            .font(.caption)
                                            .foregroundColor(.gray)
                                    }
                                    Spacer()
                                    if a.id == state.activeAccountID {
                                        Text("ACTIVE")
                                            .font(.caption)
                                            .fontWeight(.bold)
                                            .foregroundColor(.novaGreen)
                                    }
                                }
                            }
                            .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                Button {
                                    state.setActiveAccount(a.id)
                                } label: { Label("Set Active", systemImage: "checkmark.circle") }
                                .tint(.novaGreen)
                            }
                        }
                        .onDelete { idxSet in
                            // Keep simple: delete accounts (but never delete last one)
                            if accounts.count <= 1 { return }
                            for i in idxSet {
                                context.delete(accounts[i])
                            }
                            try? context.save()
                            state.ensureActiveAccount(accounts: accounts.filter { !$0.isArchived })
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Accounts")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        showAdd = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showAdd) {
                AccountEditorSheet(mode: .add, account: nil)
                    .environmentObject(theme)
                    .environmentObject(state)
            }
            .sheet(item: $editAccount) { acc in
                AccountEditorSheet(mode: .edit, account: acc)
                    .environmentObject(theme)
                    .environmentObject(state)
            }
        }
    }
}

struct AccountEditorSheet: View {
    enum Mode { case add, edit }

    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let mode: Mode
    let account: NovaAccount?

    @State private var name: String = ""
    @State private var starting: String = "5000"
    @State private var dailyGoalRate: Double = 0.05

    var body: some View {
        NavigationStack {
            Form {
                Section("Account") {
                    TextField("Name", text: $name)
                    TextField("Starting Balance", text: $starting).keyboardType(.decimalPad)

                    Slider(value: $dailyGoalRate, in: 0...0.20, step: 0.005)
                    Text("Daily goal = \(Int(dailyGoalRate*100))%")
                        .font(.caption)
                }
            }
            .navigationTitle(mode == .add ? "New Account" : "Edit Account")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(mode == .add ? "Save" : "Update") {
                        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        let s = Double(starting.replacingOccurrences(of: ",", with: ".")) ?? 0
                        guard !n.isEmpty else { Haptics.notify(.error); return }

                        if mode == .add {
                            let a = NovaAccount(name: n, startingBalance: s, dailyGoalRate: dailyGoalRate)
                            context.insert(a)
                            try? context.save()
                            state.setActiveAccount(a.id)
                        } else if let a = account {
                            a.name = n
                            a.startingBalance = s
                            a.dailyGoalRate = dailyGoalRate
                            try? context.save()
                        }
                        Haptics.notify(.success)
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
            .onAppear {
                if let a = account {
                    name = a.name
                    starting = String(format: "%.2f", a.startingBalance)
                    dailyGoalRate = a.dailyGoalRate
                }
            }
        }
    }
}

// MARK: - Path (Gold mission ✅)

struct PathCard: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState
    @Environment(\.modelContext) private var context

    let accounts: [NovaAccount]
    let trades: [NovaTrade]
    let challenges: [NovaChallenge]

    @State private var showEdit = false

    private var activeAcc: NovaAccount? { NovaLogic.activeAccount(accounts: accounts.filter { !$0.isArchived }, activeId: state.activeAccountID) }
    private var aid: UUID { activeAcc?.id ?? UUID() }

    private var activeChallenge: NovaChallenge? { NovaLogic.activeChallenge(for: aid, all: challenges) }

    private var balance: Double {
        guard let a = activeAcc else { return 0 }
        return NovaLogic.balance(account: a, trades: trades)
    }

    private var target: Double { activeChallenge?.targetBalance ?? 1_000_000 }
    private var rate: Double { activeChallenge?.dailyRate ?? 0.05 }
    private var progress: Double { target > 0 ? min(1.0, balance / target) : 0 }

    private var todaysMissionAmount: Int { Int((balance * rate).rounded()) }

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("THE PATH")
                    .font(.headline)
                    .foregroundColor(theme.textPrimary)
                    .fontWeight(.black)
                Spacer()
                Button("Edit") { showEdit = true }
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(.novaGreen)
            }

            ZStack {
                Circle().stroke(theme.border, lineWidth: 20)
                Circle()
                    .trim(from: 0, to: min(1.0, progress))
                    .stroke(Color.primaryGradient, style: StrokeStyle(lineWidth: 20, lineCap: .round))
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 6) {
                    Text("$\(Int(balance))")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .foregroundColor(theme.textPrimary)
                    Text("of $\(Int(target))")
                        .font(.caption)
                        .foregroundColor(theme.textSecondary)
                }
            }
            .frame(height: 220)

            // ✅ Gold background + Gold text request
            VStack(spacing: 8) {
                Text("TODAY'S MISSION  •  \(Int(rate*100))%")
                    .font(.caption).bold()
                    .foregroundColor(.novaGold)

                Text("Make $\(todaysMissionAmount)")
                    .font(.title2)
                    .fontWeight(.black)
                    .foregroundColor(theme.textPrimary)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .background(Color.novaGold.opacity(theme.darkMode ? 0.22 : 0.14))
            .cornerRadius(16)
        }
        .padding()
        .modifier(GlossyCard())
        .sheet(isPresented: $showEdit) {
            ChallengeEditorSheet(accountId: aid)
                .environmentObject(theme)
                .environmentObject(state)
        }
    }
}

struct ChallengeEditorSheet: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \NovaAccount.createdAt, order: .reverse) private var accounts: [NovaAccount]
    @Query(sort: \NovaChallenge.createdAt, order: .reverse) private var challenges: [NovaChallenge]

    let accountId: UUID

    @State private var dailyGoalRate: Double = 0.05

    @State private var newTitle = ""
    @State private var newTarget = "1000000"
    @State private var newRate = "0.05"

    private var account: NovaAccount? { accounts.first(where: { $0.id == accountId }) }
    private var accChallenges: [NovaChallenge] { challenges.filter { $0.accountId == accountId } }

    var body: some View {
        NavigationStack {
            Form {
                Section("Daily Goal Rate (Active Account)") {
                    Slider(value: $dailyGoalRate, in: 0...0.20, step: 0.005)
                    Text("Daily goal = \(Int(dailyGoalRate*100))% of balance")
                        .font(.caption)
                }

                Section("Challenges") {
                    ForEach(accChallenges) { ch in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(ch.title).fontWeight(.bold)
                                Text("Target: $\(Int(ch.targetBalance)) • Rate: \(Int(ch.dailyRate*100))%")
                                    .font(.caption)
                                    .foregroundColor(.gray)
                            }
                            Spacer()
                            if ch.isActive && ch.completedAt == nil {
                                Text("ACTIVE").font(.caption).fontWeight(.bold).foregroundColor(.novaGreen)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            // set active
                            for c in accChallenges {
                                c.isActive = (c.id == ch.id)
                                if c.isActive && c.completedAt != nil { c.completedAt = nil }
                            }
                            try? context.save()
                        }
                    }
                }

                Section("Add Challenge") {
                    TextField("Title", text: $newTitle)
                    TextField("Target Balance", text: $newTarget).keyboardType(.numberPad)
                    TextField("Daily Rate (e.g 0.05)", text: $newRate).keyboardType(.decimalPad)

                    Button("Add") {
                        let t = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                        let target = Double(newTarget) ?? 1_000_000
                        let rate = Double(newRate) ?? 0.05
                        if !t.isEmpty {
                            let c = NovaChallenge(accountId: accountId, title: t, targetBalance: target, dailyRate: rate, isActive: false)
                            context.insert(c)
                            try? context.save()
                            newTitle = ""
                            newTarget = "1000000"
                            newRate = "0.05"
                        } else { Haptics.notify(.error) }
                    }
                }
            }
            .navigationTitle("Edit Path")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let a = account {
                            a.dailyGoalRate = dailyGoalRate
                            try? context.save()
                        }
                        dismiss()
                    }.fontWeight(.bold)
                }
            }
            .onAppear {
                dailyGoalRate = account?.dailyGoalRate ?? 0.05
            }
        }
    }
}

// MARK: - Profit by ticker chart

struct TickerPnLCard: View {
    @EnvironmentObject var theme: AppTheme
    let trades: [NovaTrade]
    let accountId: UUID

    private var tickerPerformance: [(symbol: String, pnl: Double)] {
        let filtered = trades.filter { $0.accountId == accountId }
        let grouped = Dictionary(grouping: filtered) { $0.symbol.uppercased() }
        return grouped.keys.sorted().map { ($0, grouped[$0]?.reduce(0) { $0 + $1.pnl } ?? 0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("PROFIT BY TICKER")
                .font(.caption).bold()
                .foregroundColor(theme.textSecondary)

            if tickerPerformance.isEmpty {
                Text("No data")
                    .font(.caption)
                    .foregroundColor(theme.textSecondary)
                    .padding(.vertical, 10)
            } else {
                Chart {
                    ForEach(tickerPerformance, id: \.symbol) { item in
                        BarMark(
                            x: .value("Symbol", item.symbol),
                            y: .value("PnL", item.pnl)
                        )
                        .foregroundStyle(item.pnl >= 0 ? Color.novaGreen : Color.novaRed)
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic) { _ in
                        AxisGridLine().foregroundStyle(theme.border)
                        AxisValueLabel().foregroundStyle(theme.textPrimary)
                    }
                }
                .chartYAxis {
                    AxisMarks(values: .automatic) { _ in
                        AxisGridLine().foregroundStyle(theme.border)
                        AxisValueLabel().foregroundStyle(theme.textPrimary)
                    }
                }
                .frame(height: 220)
            }
        }
        .padding()
        .modifier(GlossyCard())
    }
}
