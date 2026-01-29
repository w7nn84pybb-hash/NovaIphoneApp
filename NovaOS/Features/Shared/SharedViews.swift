import SwiftUI
import SwiftData
import Charts
import PhotosUI

struct PillField: View {
    @EnvironmentObject var theme: AppTheme
    let icon: String
    var placeholder: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundColor(theme.textSecondary)
            TextField(placeholder, text: $text)
                .textInputAutocapitalization(.characters)
                .foregroundColor(theme.textPrimary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(theme.card)
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.border, lineWidth: 1))
    }
}

/// ✅ No Add Account button here (per your request). Only switch accounts.
struct AccountsStrip: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState

    let accounts: [NovaAccount]
    let trades: [NovaTrade]

    var body: some View {
        let visible = accounts.filter { !$0.isArchived }

        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(visible) { a in
                    let isActive = (a.id == state.activeAccountID)
                    let bal = state.balance(account: a, trades: trades)

                    Button {
                        state.setActiveAccount(a.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(a.name)
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundColor(theme.textSecondary)

                            Text(money(bal))
                                .font(.system(size: 16, weight: .black, design: .rounded))
                                .foregroundColor(theme.textPrimary)

                            Text(isActive ? "ACTIVE" : "")
                                .font(.caption2)
                                .fontWeight(.bold)
                                .foregroundColor(.novaGreen)
                                .opacity(isActive ? 1 : 0)
                        }
                        .padding(12)
                        .frame(width: 160, alignment: .leading)
                        .background(theme.card)
                        .cornerRadius(16)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(isActive ? Color.novaGreen : theme.border, lineWidth: isActive ? 2 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
        }
    }
}

struct TotalBalanceHeader: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState

    let accounts: [NovaAccount]
    let trades: [NovaTrade]

    var body: some View {
        let total = state.totalBalanceAllAccounts(accounts: accounts, trades: trades)
        let activeName = NovaLogic.activeAccount(accounts: accounts.filter { !$0.isArchived }, activeId: state.activeAccountID)?.name ?? "—"

        VStack(alignment: .leading, spacing: 6) {
            Text("TOTAL")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(theme.textSecondary)

            Text(money(total))
                .font(.system(size: 36, weight: .black, design: .rounded))
                .foregroundColor(theme.darkMode ? .white : .black)

            Text("Active: \(activeName)")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(theme.textSecondary)
        }
        .padding(.horizontal)
        .padding(.top, 6)
    }
}

struct TradeRowCard: View {
    @EnvironmentObject var theme: AppTheme
    let trade: NovaTrade

    var body: some View {
        HStack(spacing: 14) {
            if let id = trade.imageFilename, let ui = ImageStore.load(filename: id) {
                Image(uiImage: ui)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 54, height: 54)
                    .cornerRadius(14)
                    .clipped()
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(trade.pnl >= 0 ? Color.novaGreen.opacity(0.14) : Color.novaRed.opacity(0.14))
                        .frame(width: 54, height: 54)
                    Image(systemName: trade.pnl >= 0 ? "arrow.up" : "arrow.down")
                        .font(.system(size: 18, weight: .black))
                        .foregroundColor(trade.pnl >= 0 ? .novaGreen : .novaRed)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(trade.symbol)
                        .font(.headline)
                        .fontWeight(.black)
                        .foregroundColor(theme.textPrimary)

                    NovaBadge(text: trade.strategy, color: trade.pnl >= 0 ? .novaGreen : .novaRed)

                    Spacer(minLength: 0)
                }

                HStack(spacing: 8) {
                    Text(trade.date.formatted(.dateTime.month().day().hour().minute()))
                        .font(.caption)
                        .foregroundColor(theme.textSecondary)

                    NovaBadge(text: trade.mood, color: .novaPurple)

                    Spacer(minLength: 0)
                }

                if let p = trade.pricePaid, p > 0 {
                    Text("Price: $\(String(format: "%.2f", p))")
                        .font(.caption2)
                        .foregroundColor(theme.textSecondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 6) {
                Text(money(trade.pnl))
                    .font(.system(.body, design: .rounded))
                    .fontWeight(.black)
                    .foregroundColor(trade.pnl >= 0 ? .novaGreen : .novaRed)

                Text(trade.type.uppercased())
                    .font(.caption2)
                    .fontWeight(.bold)
                    .foregroundColor(theme.textSecondary)
            }
        }
        .padding()
        .modifier(GlossyCard())
    }
}
