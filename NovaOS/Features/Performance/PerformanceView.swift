import SwiftUI
import SwiftData
import Charts

struct PerformanceView: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState

    @Query(sort: \NovaAccount.createdAt, order: .reverse) private var accounts: [NovaAccount]
    @Query(sort: \NovaTrade.date, order: .reverse) private var trades: [NovaTrade]

    enum RangeSel: Int, CaseIterable { case d30 = 30, d60 = 60, d90 = 90 }
    @State private var range: RangeSel = .d30

    // ✅ Year selector (requested)
    @State private var selectedYear: Int = Calendar.current.component(.year, from: Date())

    private var activeAccountId: UUID {
        let active = NovaLogic.activeAccount(accounts: accounts.filter { !$0.isArchived }, activeId: state.activeAccountID)
        return active?.id ?? accounts.first?.id ?? UUID()
    }

    private var years: [Int] {
        NovaLogic.availableYears(trades: trades, accountId: activeAccountId)
    }

    private var series: [(day: Date, pnl: Double)] {
        // Use last days view (fast + clean)
        NovaLogic.dailySeries(lastDays: range.rawValue, trades: trades, accountId: activeAccountId)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                theme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 14) {
                        header
                        AccountsStrip(accounts: accounts, trades: trades)
                            .environmentObject(theme)
                            .environmentObject(state)

                        rangePickerCard
                        pnlChartCard
                        byPriceCard

                        Spacer(minLength: 20)
                    }
                    .padding(.top, 10)
                }
            }
            .navigationBarHidden(true)
            .onAppear {
                state.ensureActiveAccount(accounts: accounts.filter { !$0.isArchived })
                selectedYear = years.first ?? Calendar.current.component(.year, from: Date())
            }
        }
    }

    private var header: some View {
        HStack {
            Text("Performance")
                .font(.title)
                .fontWeight(.black)
                .foregroundColor(theme.textPrimary)

            Spacer()

            Menu {
                ForEach(years, id: \.self) { y in
                    Button("\(y)") { selectedYear = y }
                }
            } label: {
                HStack(spacing: 8) {
                    Text("\(selectedYear)")
                        .font(.caption)
                        .fontWeight(.bold)
                    Image(systemName: "chevron.down")
                        .font(.caption2)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(theme.card)
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border, lineWidth: 1))
                .foregroundColor(theme.textPrimary)
            }
        }
        .padding(.horizontal)
    }

    private var rangePickerCard: some View {
        HStack(spacing: 0) {
            ForEach(RangeSel.allCases, id: \.self) { r in
                Button {
                    range = r
                    Haptics.play(.light)
                } label: {
                    Text("\(r.rawValue) days")
                        .font(.caption)
                        .fontWeight(.bold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(range == r ? theme.card : theme.fieldFill)
                        .foregroundColor(theme.textPrimary)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.border, lineWidth: 1))
        .padding(.horizontal)
    }

    private var pnlChartCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Chart {
                ForEach(series, id: \.day) { item in
                    BarMark(
                        x: .value("Day", item.day),
                        y: .value("PnL", item.pnl)
                    )
                    .foregroundStyle(item.pnl >= 0 ? Color.novaGreen : Color.novaRed)
                }
                RuleMark(y: .value("Zero", 0))
                    .foregroundStyle(theme.border)
            }
            .chartXAxis {
                // ✅ Make 90d easy to read (no merging)
                let stride = (range == .d90) ? 14 : 7
                AxisMarks(values: .stride(by: .day, count: stride)) { _ in
                    AxisGridLine().foregroundStyle(theme.border)
                    AxisValueLabel().foregroundStyle(theme.textSecondary)
                }
            }
            .chartYAxis {
                AxisMarks(values: .automatic(desiredCount: 5)) { _ in
                    AxisGridLine().foregroundStyle(theme.border)
                    AxisValueLabel().foregroundStyle(theme.textSecondary)
                }
            }
            .frame(height: 220)
        }
        .padding()
        .modifier(GlossyCard())
        .padding(.horizontal)
    }

    private var byPriceCard: some View {
        let bins = NovaLogic.pnlByPriceBins(trades: trades, accountId: activeAccountId)

        return VStack(alignment: .leading, spacing: 10) {
            Text("By price")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(theme.textSecondary)

            Chart {
                ForEach(bins) { b in
                    BarMark(
                        x: .value("PnL", b.pnl),
                        y: .value("Bin", b.label)
                    )
                    .foregroundStyle(b.pnl >= 0 ? Color.novaGreen : Color.novaRed)
                }
                RuleMark(x: .value("Zero", 0))
                    .foregroundStyle(theme.border)
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                    AxisGridLine().foregroundStyle(theme.border)
                    AxisValueLabel().foregroundStyle(theme.textSecondary)
                }
            }
            .chartYAxis {
                AxisMarks(values: .automatic) { _ in
                    AxisGridLine().foregroundStyle(theme.border)
                    AxisValueLabel().foregroundStyle(theme.textSecondary)
                }
            }
            .frame(height: 180)
        }
        .padding()
        .modifier(GlossyCard())
        .padding(.horizontal)
    }
}
