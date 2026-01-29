import SwiftUI
import SwiftData
import PhotosUI

struct TradesView: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState

    @Query(sort: \NovaAccount.createdAt, order: .reverse) private var accounts: [NovaAccount]
    @Query(sort: \NovaTrade.date, order: .reverse) private var trades: [NovaTrade]

    @State private var monthStart: Date = Calendar.current.dateInterval(of: .month, for: Date())?.start ?? Date()
    @State private var searchSymbol: String = ""

    enum ResultFilter: String, CaseIterable { case all = "All", profit = "Profit", loss = "Loss" }
    @State private var resultFilter: ResultFilter = .all

    private var cal: Calendar { Calendar.current }
    private var monthTitle: String { monthStart.formatted(.dateTime.month(.wide).year()) }
    private var monthEnd: Date { cal.date(byAdding: .month, value: 1, to: monthStart) ?? Date() }

    @State private var showAdd = false
    @State private var selectedTrade: NovaTrade? = nil
    @State private var showEdit = false

    private func shiftMonth(_ delta: Int) {
        if let next = cal.date(byAdding: .month, value: delta, to: monthStart),
           let start = cal.dateInterval(of: .month, for: next)?.start {
            monthStart = start
        }
    }

    private var activeAccountId: UUID {
        let active = NovaLogic.activeAccount(accounts: accounts.filter { !$0.isArchived }, activeId: state.activeAccountID)
        return active?.id ?? accounts.first?.id ?? UUID()
    }

    private var filteredTrades: [NovaTrade] {
        trades.filter { t in
            guard t.accountId == activeAccountId else { return false }
            if !(t.date >= monthStart && t.date < monthEnd) { return false }
            let s = searchSymbol.trimmingCharacters(in: .whitespacesAndNewlines)
            if !s.isEmpty, !t.symbol.localizedCaseInsensitiveContains(s) { return false }
            switch resultFilter {
            case .all: return true
            case .profit: return t.pnl > 0
            case .loss: return t.pnl < 0
            }
        }
    }

    private var monthPnL: Double { filteredTrades.reduce(0) { $0 + $1.pnl } }

    var body: some View {
        NavigationStack {
            ZStack {
                theme.background.ignoresSafeArea()

                VStack(spacing: 12) {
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
                            .font(.headline)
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
                    .padding(.top, 10)

                    AccountsStrip(accounts: accounts, trades: trades)
                        .environmentObject(theme)
                        .environmentObject(state)

                    HStack {
                        PillField(icon: "magnifyingglass", placeholder: "Search symbol…", text: $searchSymbol)
                        Button { showAdd = true } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .foregroundColor(.novaGreen)
                        }
                    }
                    .padding(.horizontal)

                    Picker("Filter", selection: $resultFilter) {
                        ForEach(ResultFilter.allCases, id: \.self) { f in Text(f.rawValue).tag(f) }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)

                    HStack {
                        Text("Month P&L:")
                            .foregroundColor(theme.textSecondary)
                            .font(.subheadline)
                            .fontWeight(.bold)
                        Text(money(monthPnL))
                            .foregroundColor(monthPnL >= 0 ? .novaGreen : .novaRed)
                            .font(.system(size: 18, weight: .black, design: .rounded))
                        Spacer()
                        Text("\(filteredTrades.count) trades")
                            .foregroundColor(theme.textSecondary)
                            .font(.caption)
                            .fontWeight(.bold)
                    }
                    .padding(.horizontal)

                    ScrollView {
                        VStack(spacing: 12) {
                            if filteredTrades.isEmpty {
                                Text("No trades in this month.")
                                    .foregroundColor(theme.textSecondary)
                                    .padding(.top, 30)
                            } else {
                                ForEach(filteredTrades) { t in
                                    TradeRowButton(t: t, onTap: { selectedTrade = t }, onEdit: {
                                        selectedTrade = t
                                        showEdit = true
                                    })
                                }
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 20)
                    }
                }
            }
            .navigationTitle("Trades")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showAdd) {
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
            .onAppear {
                state.ensureActiveAccount(accounts: accounts.filter { !$0.isArchived })
            }
        }
    }
}

private struct TradeRowButton: View {
    @Environment(\.modelContext) private var context
    let t: NovaTrade
    let onTap: () -> Void
    let onEdit: () -> Void

    var body: some View {
        Button(action: onTap) {
            TradeRowCard(trade: t)
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                context.delete(t)
                try? context.save()
            } label: { Label("Delete", systemImage: "trash") }
            .tint(.novaRed)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button(action: onEdit) {
                Label("Edit", systemImage: "pencil")
            }
            .tint(.blue)
        }
    }
}

// MARK: - Trade Editor + Detail

struct TradeEditorView: View {
    enum Mode { case add, edit }

    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \NovaAccount.createdAt, order: .reverse) private var accounts: [NovaAccount]
    @Query(sort: \NovaTrade.date, order: .reverse) private var allTrades: [NovaTrade]

    let mode: Mode
    let existing: NovaTrade?

    @State private var symbol: String = ""
    @State private var tradeType: String = "Call"
    @State private var strategy: String = "Breakout"
    @State private var mood: String = "Zen"
    @State private var date: Date = Date()

    @State private var isProfit: Bool = true
    @State private var pnlAmount: String = ""
    @State private var pricePaid: String = ""
    @State private var notes: String = ""

    @State private var selectedItem: PhotosPickerItem? = nil
    @State private var selectedImageData: Data? = nil

    private let tradeTypes = ["Call", "Put", "Stock"]
    private let strategies = ["Breakout", "Reversal", "Trend", "Lotto"]
    private let moods = ["Zen", "Calm", "Focused", "FOMO", "Greed", "Tilt", "Revenge"]

    private var activeAccountId: UUID {
        let active = NovaLogic.activeAccount(accounts: accounts.filter { !$0.isArchived }, activeId: state.activeAccountID)
        return active?.id ?? accounts.first?.id ?? UUID()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {

                    block(title: "Execution") {
                        TextField("PLTR", text: $symbol)
                            .textInputAutocapitalization(.characters)

                        menuRow("Type", selection: $tradeType, options: tradeTypes)

                        DatePicker("Time", selection: $date)
                    }

                    block(title: "P&L") {
                        Picker("", selection: $isProfit) {
                            Text("Profit").tag(true)
                            Text("Loss").tag(false)
                        }
                        .pickerStyle(.segmented)

                        TextField("PnL Amount", text: $pnlAmount)
                            .keyboardType(.decimalPad)

                        TextField("Price/Premium (optional)", text: $pricePaid)
                            .keyboardType(.decimalPad)
                    }

                    block(title: "Setup") {
                        menuRow("Strategy", selection: $strategy, options: strategies)
                        menuRow("Mood", selection: $mood, options: moods)
                    }

                    block(title: "Chart (optional)") {
                        PhotosPicker(selection: $selectedItem, matching: .images) {
                            HStack {
                                Image(systemName: "photo.on.rectangle.angled")
                                Text(selectedImageData == nil ? "Upload Image" : "Image Selected ✅")
                                Spacer()
                            }
                        }
                        .onChange(of: selectedItem) { _, newItem in
                            Task {
                                guard let newItem else { return }
                                if let data = try? await newItem.loadTransferable(type: Data.self) {
                                    selectedImageData = data
                                }
                            }
                        }
                    }

                    block(title: "Notes") {
                        TextEditor(text: $notes)
                            .frame(minHeight: 120)
                    }
                }
                .padding()
            }
            .background(theme.background.ignoresSafeArea())
            .navigationTitle(mode == .add ? "Add Execution" : "Edit Execution")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(mode == .add ? "Save" : "Update") { save() }
                        .foregroundColor(.novaGreen)
                        .fontWeight(.bold)
                }
            }
            .onAppear { loadExistingIfNeeded() }
        }
    }

    private func block<Content: View>(title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.caption).bold()
                .foregroundColor(theme.textSecondary)

            VStack(alignment: .leading, spacing: 10) {
                content()
                    .foregroundColor(theme.textPrimary)
                    .padding(12)
                    .background(theme.fieldFill)
                    .cornerRadius(14)
            }
        }
        .padding()
        .modifier(GlossyCard())
    }

    private func menuRow(_ title: String, selection: Binding<String>, options: [String]) -> some View {
        Menu {
            ForEach(options, id: \.self) { opt in
                Button(opt) { selection.wrappedValue = opt }
            }
        } label: {
            HStack {
                Text("\(title): ").foregroundColor(theme.textSecondary).fontWeight(.bold)
                Text(selection.wrappedValue).fontWeight(.black)
                Spacer()
                Image(systemName: "chevron.down").font(.caption).foregroundColor(theme.textSecondary)
            }
        }
    }

    private func loadExistingIfNeeded() {
        guard let t = existing else { return }
        symbol = t.symbol
        tradeType = t.type
        strategy = t.strategy
        mood = t.mood
        date = t.date
        notes = t.notes
        isProfit = t.pnl >= 0
        pnlAmount = String(format: "%.2f", abs(t.pnl))
        if let pp = t.pricePaid { pricePaid = String(format: "%.2f", pp) }
    }

    private func save() {
        if state.isShieldEnabled && state.isIronDomeActive {
            Haptics.notify(.error)
            dismiss()
            return
        }

        let amt = Double(pnlAmount.replacingOccurrences(of: ",", with: ".")) ?? 0
        let pnl = isProfit ? amt : -amt
        let pp = Double(pricePaid.replacingOccurrences(of: ",", with: "."))

        let sym = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !sym.isEmpty else { Haptics.notify(.error); return }

        var imageName: String? = existing?.imageFilename
        if let data = selectedImageData {
            imageName = ImageStore.saveJPEG(data)
        }

        if mode == .add {
            let t = NovaTrade(
                accountId: activeAccountId,
                symbol: sym,
                type: tradeType,
                pnl: pnl,
                date: date,
                notes: notes,
                strategy: strategy,
                mood: mood,
                imageFilename: imageName,
                pricePaid: pp
            )
            context.insert(t)
        } else if let t = existing {
            t.accountId = activeAccountId
            t.symbol = sym
            t.type = tradeType
            t.pnl = pnl
            t.date = date
            t.notes = notes
            t.strategy = strategy
            t.mood = mood
            t.imageFilename = imageName
            t.pricePaid = pp
        }

        try? context.save()

        // ✅ restore IronDome + Tilt behaviors
        let todayPnL = NovaLogic.todaysPnL(trades: allTrades, accountId: activeAccountId)
        state.checkIronDomeRules(todaysPnL: todayPnL)
        if ["TILT", "REVENGE", "FOMO"].contains(mood.uppercased()) { state.triggerTiltLock() }

        // ✅ auto-advance path
        ChallengeEngine.checkAutoAdvance(context: context, accountId: activeAccountId)

        Haptics.notify(.success)
        dismiss()
    }
}

struct TradeQuickDetailSheet: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState
    @Environment(\.dismiss) private var dismiss

    let trade: NovaTrade

    var body: some View {
        NavigationStack {
            ZStack {
                theme.background.ignoresSafeArea()
                VStack(spacing: 12) {
                    TradeRowCard(trade: trade)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Notes")
                            .font(.headline)
                            .foregroundColor(theme.textPrimary)

                        Text(trade.notes.isEmpty ? "—" : trade.notes)
                            .foregroundColor(theme.textPrimary)
                            .padding()
                            .background(theme.card)
                            .cornerRadius(16)
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border, lineWidth: 1))
                    }
                    .padding()

                    Spacer()
                }
                .padding()
            }
            .navigationTitle("Execution")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
    }
}
