import SwiftUI
import SwiftData

struct CalendarMonthView: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState

    @Query(sort: \NovaAccount.createdAt, order: .reverse) private var accounts: [NovaAccount]
    @Query(sort: \NovaTrade.date, order: .reverse) private var trades: [NovaTrade]

    @State private var monthStart: Date = Calendar.current.dateInterval(of: .month, for: Date())?.start ?? Date()
    @State private var selectedDay: Date? = nil

    private var cal: Calendar { Calendar.current }
    private var monthTitle: String { monthStart.formatted(.dateTime.month(.wide).year()) }
    private var monthEnd: Date { cal.date(byAdding: .month, value: 1, to: monthStart) ?? Date() }

    private func shiftMonth(_ delta: Int) {
        if let next = cal.date(byAdding: .month, value: delta, to: monthStart),
           let start = cal.dateInterval(of: .month, for: next)?.start {
            monthStart = start
        }
    }

    private func daysGrid() -> [Date?] {
        let first = monthStart
        let weekday = cal.component(.weekday, from: first) // 1..7
        let leading = (weekday - cal.firstWeekday + 7) % 7

        var days: [Date?] = Array(repeating: nil, count: leading)

        let range = cal.range(of: .day, in: .month, for: first) ?? 1..<2
        for d in range {
            if let date = cal.date(bySetting: .day, value: d, of: first) {
                days.append(date)
            }
        }
        while days.count % 7 != 0 { days.append(nil) }
        return days
    }

    var body: some View {
        let active = NovaLogic.activeAccount(accounts: accounts.filter { !$0.isArchived }, activeId: state.activeAccountID)
        let aid = active?.id

        NavigationStack {
            ZStack {
                theme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 14) {

                        HStack {
                            Button { shiftMonth(-1) } label: {
                                Image(systemName: "chevron.left")
                                    .foregroundColor(theme.textPrimary)
                                    .padding(10)
                                    .background(theme.card)
                                    .cornerRadius(12)
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border, lineWidth: 1))
                            }

                            Spacer()

                            Text(monthTitle)
                                .font(.title3)
                                .fontWeight(.black)
                                .foregroundColor(theme.textPrimary)

                            Spacer()

                            Button { shiftMonth(1) } label: {
                                Image(systemName: "chevron.right")
                                    .foregroundColor(theme.textPrimary)
                                    .padding(10)
                                    .background(theme.card)
                                    .cornerRadius(12)
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border, lineWidth: 1))
                            }
                        }
                        .padding(.horizontal)
                        .padding(.top, 8)

                        AccountsStrip(accounts: accounts, trades: trades)
                            .environmentObject(theme)
                            .environmentObject(state)

                        VStack(spacing: 10) {
                            let grid = daysGrid()

                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {

                                ForEach(["S","M","T","W","T","F","S"], id: \.self) { w in
                                    Text(w)
                                        .font(.caption2)
                                        .fontWeight(.bold)
                                        .foregroundColor(theme.textSecondary)
                                }

                                ForEach(Array(grid.enumerated()), id: \.offset) { _, d in
                                    if let d, let aid {
                                        let pnl = (d >= monthStart && d < monthEnd) ? NovaLogic.pnl(forDay: d, trades: trades, accountId: aid) : 0
                                        Button {
                                            selectedDay = d
                                        } label: {
                                            VStack(spacing: 6) {
                                                Text("\(cal.component(.day, from: d))")
                                                    .font(.system(size: 12, weight: .bold))
                                                    .foregroundColor(theme.textPrimary)

                                                Text(pnl == 0 ? "" : "\(Int(pnl.rounded()))")
                                                    .font(.system(size: 10, weight: .black, design: .rounded))
                                                    .foregroundColor(pnl > 0 ? .novaGreen : (pnl < 0 ? .novaRed : theme.textSecondary))
                                                    .lineLimit(1)
                                                    .minimumScaleFactor(0.7)
                                            }
                                            .frame(height: 44)
                                            .frame(maxWidth: .infinity)
                                            .background(pnl > 0 ? Color.novaGreen.opacity(0.18) : (pnl < 0 ? Color.novaRed.opacity(0.18) : theme.card))
                                            .cornerRadius(12)
                                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border, lineWidth: 1))
                                        }
                                        .buttonStyle(.plain)
                                    } else {
                                        Color.clear.frame(height: 44)
                                    }
                                }
                            }
                        }
                        .padding()
                        .modifier(GlossyCard())
                        .padding(.horizontal)

                        Spacer(minLength: 20)
                    }
                }
            }
            .navigationTitle("Calendar")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: Binding(
                get: { selectedDay.map { DayBox(day: $0) } },
                set: { _ in selectedDay = nil }
            )) { box in
                DayTradesSheet(day: box.day)
                    .environmentObject(theme)
                    .environmentObject(state)
            }
            .onAppear {
                state.ensureActiveAccount(accounts: accounts.filter { !$0.isArchived })
            }
        }
    }
}

struct DayBox: Identifiable {
    let id = UUID()
    let day: Date
}

struct DayTradesSheet: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \NovaAccount.createdAt, order: .reverse) private var accounts: [NovaAccount]
    @Query(sort: \NovaTrade.date, order: .reverse) private var trades: [NovaTrade]

    let day: Date

    @State private var selectedTrade: NovaTrade? = nil
    @State private var showEdit = false

    var body: some View {
        let active = NovaLogic.activeAccount(accounts: accounts.filter { !$0.isArchived }, activeId: state.activeAccountID)
        let aid = active?.id ?? UUID()
        let list = NovaLogic.trades(forDay: day, trades: trades, accountId: aid)
        let pnl = NovaLogic.pnl(forDay: day, trades: trades, accountId: aid)

        NavigationStack {
            ZStack {
                theme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 12) {
                        HStack {
                            Text(day.formatted(.dateTime.month().day().year()))
                                .font(.title3)
                                .fontWeight(.black)
                                .foregroundColor(theme.textPrimary)
                            Spacer()
                            Text(money(pnl))
                                .font(.system(size: 18, weight: .black, design: .rounded))
                                .foregroundColor(pnl >= 0 ? .novaGreen : .novaRed)
                        }
                        .padding(.horizontal)

                        if list.isEmpty {
                            Text("No trades for this day.")
                                .foregroundColor(theme.textSecondary)
                                .padding(.top, 30)
                        } else {
                            VStack(spacing: 12) {
                                ForEach(list) { t in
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
                            .padding(.horizontal)
                        }

                        Spacer(minLength: 20)
                    }
                    .padding(.top, 10)
                }
            }
            .navigationTitle("Day Trades")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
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
        }
    }
}
