import SwiftUI

struct ChecklistStatusCard: View {
    @EnvironmentObject var theme: AppTheme
    let isDone: Bool

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Pre-trading checklist")
                    .font(.subheadline)
                    .fontWeight(.black)
                    .foregroundColor(theme.textPrimary)

                Text(isDone ? "Already taken" : "Required")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(isDone ? .novaGreen : .novaRed)
            }

            Spacer()

            Image(systemName: isDone ? "checkmark" : "chevron.right")
                .foregroundColor(isDone ? .novaGreen : theme.textSecondary)
                .font(.headline)
        }
        .padding()
        .background(theme.card)
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(theme.border, lineWidth: 1))
        .shadow(color: theme.shadow, radius: 10, x: 0, y: 5)
    }
}

struct CockpitReviewView: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()

            VStack(spacing: 14) {
                HStack {
                    Text("Pre-trading checklist")
                        .font(.title2)
                        .fontWeight(.black)
                        .foregroundColor(theme.textPrimary)
                    Spacer()
                    Button("Close") { dismiss() }
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(theme.textSecondary)
                }
                .padding(.horizontal)
                .padding(.top, 10)

                PreMarketCockpitCard(
                    showSkip: true,
                    onComplete: {
                        state.markCockpitDoneNow()
                        dismiss()
                    }
                )
                .padding(.horizontal)

                Spacer()
            }
        }
        .navigationBarHidden(true)
    }
}

struct PreMarketCockpitCard: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState

    var showSkip: Bool = true
    var onComplete: () -> Void = {}

    @State private var checks = [false, false, false, false]
    private let items = ["Review News", "Mark Levels", "Check Econ", "Mental Reset"]

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Cockpit")
                    .font(.headline)
                    .fontWeight(.black)
                    .foregroundColor(theme.textPrimary)

                Spacer()

                if showSkip {
                    Button("Skip") { onComplete() }
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(theme.textSecondary)
                }
            }

            Text(state.morningBriefing)
                .font(.caption)
                .foregroundColor(theme.textSecondary)
                .lineLimit(3)

            VStack(spacing: 8) {
                ForEach(0..<items.count, id: \.self) { i in
                    HStack {
                        Image(systemName: checks[i] ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(checks[i] ? .novaGreen : theme.textSecondary)
                        Text(items[i])
                            .foregroundColor(theme.textPrimary)
                        Spacer()
                    }
                    .padding(10)
                    .background(theme.fieldFill)
                    .cornerRadius(14)
                    .onTapGesture {
                        Haptics.play(.light)
                        withAnimation { checks[i].toggle() }
                    }
                }
            }

            Button {
                Haptics.notify(.success)
                onComplete()
            } label: {
                Text(!checks.contains(false) ? "Complete" : "Finish checklist")
                    .fontWeight(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(!checks.contains(false) ? Color.novaGreen : theme.fieldFill)
                    .foregroundColor(!checks.contains(false) ? .white : theme.textSecondary)
                    .cornerRadius(23)
            }
            .disabled(checks.contains(false))
        }
        .padding()
        .modifier(GlossyCard())
    }
}

struct CockpitGateView: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()

            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    Text("Pre-Market Cockpit")
                        .font(.largeTitle)
                        .fontWeight(.black)
                        .foregroundColor(theme.textPrimary)

                    Text("Required once per day. Resets at 8:00 AM CST.")
                        .font(.caption)
                        .foregroundColor(theme.textSecondary)
                }
                .padding(.top, 12)

                PreMarketCockpitCard(
                    showSkip: false,
                    onComplete: {
                        withAnimation(.spring()) { state.markCockpitDoneNow() }
                    }
                )
                .padding(.horizontal)

                Spacer()
            }
            .padding(.bottom, 18)
        }
    }
}
