import SwiftUI
import SwiftData

struct BlueprintView: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState
    @Environment(\.modelContext) private var context

    @Query(sort: \NovaAccount.createdAt, order: .reverse) private var accounts: [NovaAccount]
    @Query(sort: \NovaTradePlan.createdAt, order: .reverse) private var plans: [NovaTradePlan]
    @Query(sort: \NovaTrade.date, order: .reverse) private var trades: [NovaTrade]

    @State private var showAdd = false
    @State private var selectedPlan: NovaTradePlan? = nil
    @State private var showEdit = false

    @State private var filter: PlanStatus? = nil

    // ✅ status change prompts
    @State private var showBoughtPrompt = false
    @State private var showSoldPrompt = false
    @State private var promptPriceText = ""

    private var activeAccountId: UUID {
        let active = NovaLogic.activeAccount(accounts: accounts.filter { !$0.isArchived }, activeId: state.activeAccountID)
        return active?.id ?? accounts.first?.id ?? UUID()
    }

    private var filteredPlans: [NovaTradePlan] {
        let accPlans = plans.filter { $0.accountId == activeAccountId }
        if let f = filter { return accPlans.filter { $0.status == f } }
        return accPlans
    }

    var body: some View {
        NavigationStack {
            ZStack {
                theme.background.ignoresSafeArea()

                VStack(spacing: 12) {
                    HStack {
                        Text("Blueprint")
                            .font(.title)
                            .fontWeight(.black)
                            .foregroundColor(theme.textPrimary)
                        Spacer()
                        Button { showAdd = true } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .foregroundColor(.novaGreen)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.top, 10)

                    AccountsStrip(accounts: accounts, trades: trades)
                        .environmentObject(theme)
                        .environmentObject(state)

                    Picker("Status", selection: Binding(
                        get: { filter?.rawValue ?? "All" },
                        set: { v in filter = PlanStatus.allCases.first(where: { $0.rawValue == v }) }
                    )) {
                        Text("All").tag("All")
                        ForEach(PlanStatus.allCases, id: \.rawValue) { s in
                            Text(s.rawValue).tag(s.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)

                    ScrollView {
                        VStack(spacing: 12) {
                            if filteredPlans.isEmpty {
                                VStack(spacing: 8) {
                                    Image(systemName: "doc.text.magnifyingglass")
                                        .font(.largeTitle)
                                        .foregroundColor(theme.textSecondary)
                                    Text("No Plans")
                                        .font(.headline)
                                        .foregroundColor(theme.textSecondary)
                                    Text("Plan the trade, trade the plan.")
                                        .font(.caption)
                                        .foregroundColor(theme.textSecondary)
                                }
                                .padding(.top, 50)
                            } else {
                                ForEach(filteredPlans) { p in
                                    Button { selectedPlan = p } label: {
                                        PlanCard(plan: p, trades: trades)
                                    }
                                    .buttonStyle(.plain)
                                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                        Button(role: .destructive) {
                                            context.delete(p)
                                            try? context.save()
                                        } label: { Label("Delete", systemImage: "trash") }
                                        .tint(.novaRed)
                                    }
                                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                        Button {
                                            selectedPlan = p
                                            showEdit = true
                                        } label: { Label("Edit", systemImage: "pencil") }
                                        .tint(.blue)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 20)
                    }
                }
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showAdd) {
                AddPlanView()
                    .environmentObject(theme)
                    .environmentObject(state)
            }
            .sheet(isPresented: $showEdit) {
                if let p = selectedPlan {
                    EditPlanView(plan: p)
                        .environmentObject(theme)
                        .environmentObject(state)
                }
            }
            .sheet(item: $selectedPlan) { p in
                PlanDetailSheet(
                    plan: p,
                    onRequestBoughtPrompt: {
                        promptPriceText = ""
                        showBoughtPrompt = true
                    },
                    onRequestSoldPrompt: {
                        promptPriceText = ""
                        showSoldPrompt = true
                    }
                )
                .environmentObject(theme)
                .environmentObject(state)
            }
            .alert("Bought price?", isPresented: $showBoughtPrompt) {
                TextField("Price", text: $promptPriceText)
                    .keyboardType(.decimalPad)
                Button("Cancel", role: .cancel) { }
                Button("Save") {
                    guard let p = selectedPlan else { return }
                    let v = Double(promptPriceText.replacingOccurrences(of: ",", with: ".")) ?? 0
                    p.boughtPrice = v
                    p.boughtAt = Date()
                    p.status = .bought
                    try? context.save()
                }
            } message: {
                Text("Enter the price you bought at.")
            }
            .alert("Sold price?", isPresented: $showSoldPrompt) {
                TextField("Price", text: $promptPriceText)
                    .keyboardType(.decimalPad)
                Button("Cancel", role: .cancel) { }
                Button("Save") {
                    guard let p = selectedPlan else { return }
                    let v = Double(promptPriceText.replacingOccurrences(of: ",", with: ".")) ?? 0
                    p.soldPrice = v
                    p.soldAt = Date()
                    p.status = .sold
                    try? context.save()
                }
            } message: {
                Text("Enter the price you sold at.")
            }
            .onAppear {
                state.ensureActiveAccount(accounts: accounts.filter { !$0.isArchived })
            }
        }
    }
}

private struct PlanCard: View {
    @EnvironmentObject var theme: AppTheme
    let plan: NovaTradePlan
    let trades: [NovaTrade]

    private var realizedPnL: Double {
        trades.filter { $0.symbol.uppercased() == plan.symbol.uppercased() && $0.accountId == plan.accountId }
            .reduce(0) { $0 + $1.pnl }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(plan.symbol)
                    .font(.title2)
                    .fontWeight(.black)
                    .foregroundColor(theme.textPrimary)

                Spacer()

                NovaBadge(text: plan.status.rawValue, color: plan.status == .sold ? .novaPurple : .novaGreen)
            }

            HStack(spacing: 16) {
                tile("ENTRY", plan.entry, theme.textPrimary)
                tile("STOP", plan.stop, .novaRed)
                tile("TARGET", plan.target, .novaGreen)
            }

            HStack {
                Text("Real P&L:")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(theme.textSecondary)
                Text(money(realizedPnL))
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundColor(realizedPnL >= 0 ? .novaGreen : .novaRed)
                Spacer()
            }

            if let bp = plan.boughtPrice {
                Text("Bought: $\(String(format: "%.2f", bp))")
                    .font(.caption2)
                    .foregroundColor(theme.textSecondary)
            }
            if let sp = plan.soldPrice {
                Text("Sold: $\(String(format: "%.2f", sp))")
                    .font(.caption2)
                    .foregroundColor(theme.textSecondary)
            }

            Text(plan.thesis)
                .font(.caption)
                .foregroundColor(theme.textSecondary)
                .lineLimit(2)
        }
        .padding()
        .modifier(GlossyCard())
    }

    private func tile(_ title: String, _ v: Double, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundColor(theme.textSecondary).fontWeight(.bold)
            Text(String(format: "%.2f", v)).font(.headline).fontWeight(.black).foregroundColor(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct AddPlanView: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \NovaAccount.createdAt, order: .reverse) private var accounts: [NovaAccount]

    @State private var symbol = ""
    @State private var entry = ""
    @State private var stop = ""
    @State private var target = ""
    @State private var thesis = ""
    @State private var status: PlanStatus = .planned

    private var activeAccountId: UUID {
        let active = NovaLogic.activeAccount(accounts: accounts.filter { !$0.isArchived }, activeId: state.activeAccountID)
        return active?.id ?? accounts.first?.id ?? UUID()
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Ticker") { TextField("Symbol", text: $symbol) }
                Section("Levels") {
                    TextField("Entry", text: $entry).keyboardType(.decimalPad)
                    TextField("Stop", text: $stop).keyboardType(.decimalPad)
                    TextField("Target", text: $target).keyboardType(.decimalPad)
                }
                Section("Status") {
                    Picker("Status", selection: $status) {
                        ForEach(PlanStatus.allCases, id: \.self) { s in Text(s.rawValue).tag(s) }
                    }
                }
                Section("Thesis") { TextEditor(text: $thesis).frame(minHeight: 120) }
            }
            .navigationTitle("New Plan")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let sym = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                        if let e = Double(entry), let s = Double(stop), let t = Double(target), !sym.isEmpty {
                            let p = NovaTradePlan(accountId: activeAccountId, symbol: sym, entry: e, stop: s, target: t, thesis: thesis, status: status)
                            context.insert(p)
                            try? context.save()
                            dismiss()
                        } else { Haptics.notify(.error) }
                    }.fontWeight(.bold)
                }
            }
        }
    }
}

struct EditPlanView: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let plan: NovaTradePlan

    @State private var symbol = ""
    @State private var entry = ""
    @State private var stop = ""
    @State private var target = ""
    @State private var thesis = ""
    @State private var status: PlanStatus = .planned

    var body: some View {
        NavigationStack {
            Form {
                Section("Ticker") { TextField("Symbol", text: $symbol) }
                Section("Levels") {
                    TextField("Entry", text: $entry).keyboardType(.decimalPad)
                    TextField("Stop", text: $stop).keyboardType(.decimalPad)
                    TextField("Target", text: $target).keyboardType(.decimalPad)
                }
                Section("Status") {
                    Picker("Status", selection: $status) {
                        ForEach(PlanStatus.allCases, id: \.self) { s in Text(s.rawValue).tag(s) }
                    }
                }
                Section("Thesis") { TextEditor(text: $thesis).frame(minHeight: 120) }
            }
            .navigationTitle("Edit Plan")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Update") {
                        let sym = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                        if let e = Double(entry), let s = Double(stop), let t = Double(target), !sym.isEmpty {
                            plan.symbol = sym
                            plan.entry = e
                            plan.stop = s
                            plan.target = t
                            plan.thesis = thesis
                            plan.status = status
                            try? context.save()
                            dismiss()
                        } else { Haptics.notify(.error) }
                    }.fontWeight(.bold)
                }
            }
            .onAppear {
                symbol = plan.symbol
                entry = String(format: "%.2f", plan.entry)
                stop = String(format: "%.2f", plan.stop)
                target = String(format: "%.2f", plan.target)
                thesis = plan.thesis
                status = plan.status
            }
        }
    }
}

struct PlanDetailSheet: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \NovaTrade.date, order: .reverse) private var trades: [NovaTrade]

    let plan: NovaTradePlan
    let onRequestBoughtPrompt: () -> Void
    let onRequestSoldPrompt: () -> Void

    private var matchingTrades: [NovaTrade] {
        trades.filter { $0.accountId == plan.accountId && $0.symbol.uppercased() == plan.symbol.uppercased() }
            .sorted(by: { $0.date > $1.date })
    }

    private var realizedPnL: Double { matchingTrades.reduce(0) { $0 + $1.pnl } }

    var body: some View {
        NavigationStack {
            ZStack {
                theme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 12) {
                        PlanCard(plan: plan, trades: trades)

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Status")
                                .font(.headline)
                                .foregroundColor(theme.textPrimary)

                            HStack(spacing: 10) {
                                Button {
                                    // Planned
                                    plan.status = .planned
                                    try? context.save()
                                } label: {
                                    Text("Planned")
                                        .fontWeight(.bold)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(plan.status == .planned ? theme.card : theme.fieldFill)
                                        .cornerRadius(12)
                                }

                                Button {
                                    // ✅ Prompt Bought price
                                    onRequestBoughtPrompt()
                                } label: {
                                    Text("Bought")
                                        .fontWeight(.bold)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(plan.status == .bought ? theme.card : theme.fieldFill)
                                        .cornerRadius(12)
                                }

                                Button {
                                    // ✅ Prompt Sold price
                                    onRequestSoldPrompt()
                                } label: {
                                    Text("Sold")
                                        .fontWeight(.bold)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(plan.status == .sold ? theme.card : theme.fieldFill)
                                        .cornerRadius(12)
                                }
                            }
                        }
                        .padding()
                        .modifier(GlossyCard())
                        .padding(.horizontal)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Real Trade P&L")
                                .font(.headline)
                                .foregroundColor(theme.textPrimary)

                            Text(money(realizedPnL))
                                .font(.system(size: 22, weight: .black, design: .rounded))
                                .foregroundColor(realizedPnL >= 0 ? .novaGreen : .novaRed)

                            if let bp = plan.boughtPrice {
                                Text("Bought at: $\(String(format: "%.2f", bp))  •  \(plan.boughtAt?.formatted(.dateTime.month().day()) ?? "")")
                                    .font(.caption)
                                    .foregroundColor(theme.textSecondary)
                            }
                            if let sp = plan.soldPrice {
                                Text("Sold at: $\(String(format: "%.2f", sp))  •  \(plan.soldAt?.formatted(.dateTime.month().day()) ?? "")")
                                    .font(.caption)
                                    .foregroundColor(theme.textSecondary)
                            }
                        }
                        .padding()
                        .modifier(GlossyCard())
                        .padding(.horizontal)

                        VStack(spacing: 12) {
                            ForEach(matchingTrades) { t in
                                TradeRowCard(trade: t)
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 20)
                    }
                    .padding(.top, 10)
                }
            }
            .navigationTitle("Plan")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
    }
}
