import SwiftUI
import SwiftData

struct DashboardView: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState
    @Environment(\.modelContext) private var context

    @Query(sort: \NovaAccount.createdAt, order: .reverse) private var accounts: [NovaAccount]
    @Query(sort: \NovaTrade.date, order: .reverse) private var trades: [NovaTrade]
    @Query(sort: \NovaChallenge.createdAt, order: .reverse) private var challenges: [NovaChallenge]

    @State private var showAddTrade = false
    @State private var showShieldAlert = false

    // ✅ Restore old behavior: Today P&L opens today’s trades
    @State private var showTodayTrades = false

    // ✅ Restore old behavior: This Week opens full calendar
    @State private var showCalendar = false

    @State private var selectedTrade: NovaTrade? = nil
    @State private var showEdit = false

    private var activeAccount: NovaAccount? {
        NovaLogic.activeAccount(accounts: accounts.filter { !$0.isArchived }, activeId: state.activeAccountID)
    }

    private var activeId: UUID { activeAccount?.id ?? accounts.first?.id ?? UUID() }

    private var recentTrades: [NovaTrade] {
        Array(trades.filter { $0.accountId == activeId }.prefix(2))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                theme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {

                        TotalBalanceHeader(accounts: accounts, trades: trades)
                            .environmentObject(theme)
                            .environmentObject(state)

                        AccountsStrip(accounts: accounts, trades: trades)
                            .environmentObject(theme)
                            .environmentObject(state)

                        if state.isIronDomeActive && state.isShieldEnabled {
                            ironDomeCard.padding(.horizontal)
                        }

                        NavigationLink {
                            CockpitReviewView()
                                .environmentObject(theme)
                                .environmentObject(state)
                        } label: {
                            ChecklistStatusCard(isDone: !state.needsCockpit)
                                .padding(.horizontal)
                        }
                        .buttonStyle(.plain)

                        // ✅ Today card clickable -> today trades
                        Button {
                            showTodayTrades = true
                        } label: {
                            TodaySummaryCard(
                                account: activeAccount,
                                trades: trades,
                                challenges: challenges
                            )
                            .padding(.horizontal)
                        }
                        .buttonStyle(.plain)

                        // ✅ This week clickable -> calendar
                        Button {
                            showCalendar = true
                        } label: {
                            ThisWeekStripCard(
                                trades: trades,
                                accountId: activeId
                            )
                            .padding(.horizontal)
                        }
                        .buttonStyle(.plain)

                        // Executions header + add
                        HStack {
                            Text("EXECUTIONS")
                                .font(.caption)
                                .bold()
                                .foregroundColor(theme.textSecondary)
                            Spacer()
                            Button {
                                if state.isShieldEnabled && state.isIronDomeActive {
                                    showShieldAlert = true
                                    return
                                }
                                showAddTrade = true
                            } label: {
                                Image(systemName: "plus")
                                    .font(.headline)
                                    .fontWeight(.black)
                                    .foregroundColor(theme.textPrimary)
                                    .padding(10)
                                    .background(theme.card)
                                    .cornerRadius(14)
                                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.border, lineWidth: 1))
                            }
                        }
                        .padding(.horizontal)

                        // ✅ Executions list clickable + edit/delete restored
                        VStack(spacing: 12) {
                            if recentTrades.isEmpty {
                                Text("No executions yet.")
                                    .foregroundColor(theme.textSecondary)
                                    .padding(.top, 8)
                            } else {
                                ForEach(recentTrades) { t in
                                    Button { selectedTrade = t } label: { TradeRowCard(trade: t) }
                                        .buttonStyle(.plain)
                                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                            Button(role: .destructive) {
                                                context.delete(t)
                                                try? context.save()
                                            } label: { Label("Delete", systemImage: "trash") }
                                            .tint(.novaRed)
                                        }
                                        .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                            Button {
                                                selectedTrade = t
                                                showEdit = true
                                            } label: { Label("Edit", systemImage: "pencil") }
                                            .tint(.blue)
                                        }
                                }
                            }
                        }
                        .padding(.horizontal)

                        Spacer(minLength: 20)
                    }
                    .padding(.top, 12)
                }

                // Floating +
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Button {
                            if state.isShieldEnabled && state.isIronDomeActive {
                                showShieldAlert = true
                                return
                            }
                            Haptics.play(.medium)
                            showAddTrade = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.title)
                                .fontWeight(.black)
                                .foregroundColor(.white)
                                .frame(width: 64, height: 64)
                                .background(Color.primaryGradient)
                                .clipShape(Circle())
                                .shadow(color: Color.novaGreen.opacity(0.35), radius: 14, x: 0, y: 6)
                        }
                        .padding()
                    }
                }
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showAddTrade) {
                TradeEditorView(mode: .add, existing: nil)
                    .environmentObject(theme)
                    .environmentObject(state)
            }
            .sheet(isPresented: $showEdit) {
                if let t = selectedTrade {
                    TradeEditorView(mode: .edit, existing: t)
                        .environmentObject(theme)
                        .environmentObject(state)
                }
            }
            .sheet(item: $selectedTrade) { t in
                TradeQuickDetailSheet(trade: t)
                    .environmentObject(theme)
                    .environmentObject(state)
            }
            .sheet(isPresented: $showTodayTrades) {
                DayTradesSheet(day: Date())
                    .environmentObject(theme)
                    .environmentObject(state)
            }
            .sheet(isPresented: $showCalendar) {
                CalendarMonthView()
                    .environmentObject(theme)
                    .environmentObject(state)
            }
            .alert("Iron Dome is active", isPresented: $showShieldAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("To add/edit executions, disable Shield in Audit → gear.")
            }
            .onAppear {
                state.ensureActiveAccount(accounts: accounts.filter { !$0.isArchived })
                state.checkDomeReset()
            }
        }
    }

    private var ironDomeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "shield.slash.fill").foregroundColor(.white)
                Text("IRON DOME ACTIVE")
                    .font(.headline)
                    .fontWeight(.black)
                    .foregroundColor(.white)
                Spacer()
            }
            Text(state.ironDomeReason.isEmpty ? "—" : state.ironDomeReason)
                .font(.caption)
                .foregroundColor(.white.opacity(0.92))
            Text("Disable Shield in Audit → gear to allow editing/adding.")
                .font(.caption2)
                .foregroundColor(.white.opacity(0.85))
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color.novaRed)
        .cornerRadius(16)
    }
}

// MARK: - Today Summary Card + Week Strip

private struct TodaySummaryCard: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState

    let account: NovaAccount?
    let trades: [NovaTrade]
    let challenges: [NovaChallenge]

    private var dateTitle: String { "Today - " + Date().formatted(.dateTime.month().day().year()) }

    var body: some View {
        let aid = account?.id ?? UUID()
        let todays = NovaLogic.todaysPnL(trades: trades, accountId: aid)
        let bal = account.map { state.balance(account: $0, trades: trades) } ?? 0
        let dailyRate = account?.dailyGoalRate ?? 0.05
        let goalTarget = max(0, bal * dailyRate)
        let progress = goalTarget > 0 ? max(0, min(1, todays / goalTarget)) : 0

        VStack(alignment: .leading, spacing: 12) {

            HStack {
                Text(dateTitle)
                    .font(.subheadline)
                    .fontWeight(.black)
                    .foregroundColor(theme.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundColor(theme.textSecondary)
                    .font(.caption)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Account Balance")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(theme.textSecondary)

                Text(money(bal))
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .foregroundColor(theme.darkMode ? .white : .black)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Today's P&L: \(money(todays))")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundColor(todays >= 0 ? .novaGreen : .novaRed)

                Text("Daily goal ( \(Int(dailyRate*100))% )  •  Target \(money(goalTarget))")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(theme.textSecondary)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(theme.fieldFill)
                            .frame(height: 10)

                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.novaGreen)
                            .frame(width: max(8, progress * geo.size.width), height: 10)
                    }
                }
                .frame(height: 10)
            }
        }
        .padding()
        .background(theme.card)
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(theme.border, lineWidth: 1))
        .shadow(color: theme.shadow, radius: 10, x: 0, y: 5)
    }
}

private struct ThisWeekStripCard: View {
    @EnvironmentObject var theme: AppTheme
    let trades: [NovaTrade]
    let accountId: UUID

    private var cal: Calendar {
        var c = Calendar.current
        c.firstWeekday = 1
        return c
    }

    private func startOfWeek(for date: Date) -> Date {
        let comps = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return cal.date(from: comps) ?? date
    }

    private func weekDates() -> [Date] {
        let start = startOfWeek(for: Date())
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    private func fill(for date: Date, pnl: Double) -> Color {
        if cal.isDateInWeekend(date) { return theme.fieldFill.opacity(theme.darkMode ? 1.0 : 0.9) }
        if pnl > 0 { return .novaGreen }
        if pnl < 0 { return .novaRed }
        return theme.fieldFill.opacity(theme.darkMode ? 1.0 : 0.9)
    }

    private func textColor(_ pnl: Double) -> Color {
        pnl == 0 ? theme.textSecondary : (theme.darkMode ? .white : .black)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("This week")
                    .font(.subheadline)
                    .fontWeight(.black)
                    .foregroundColor(theme.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundColor(theme.textSecondary)
                    .font(.caption)
            }

            GeometryReader { geo in
                let totalSpacing: CGFloat = 8 * 6
                let cellW = floor((geo.size.width - totalSpacing) / 7.0)
                let cellH: CGFloat = 44

                HStack(spacing: 8) {
                    ForEach(weekDates(), id: \.self) { d in
                        let pnl = NovaLogic.pnl(forDay: d, trades: trades, accountId: accountId)
                        let day = cal.component(.day, from: d)

                        VStack(spacing: 6) {
                            Text("\(day)")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(textColor(pnl))

                            Text(pnl == 0 ? "" : "$\(Int(pnl.rounded()))")
                                .font(.system(size: 10, weight: .black, design: .rounded))
                                .foregroundColor(textColor(pnl))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(width: cellW, height: cellH)
                        .background(fill(for: d, pnl: pnl))
                        .cornerRadius(10)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.border, lineWidth: 1))
                    }
                }
                .frame(width: geo.size.width, height: cellH, alignment: .leading)
            }
            .frame(height: 44)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(theme.card)
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(theme.border, lineWidth: 1))
        .shadow(color: theme.shadow, radius: 10, x: 0, y: 5)
    }
}
