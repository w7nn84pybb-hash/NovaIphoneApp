import SwiftUI

struct ZenStationView: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState
    @Environment(\.dismiss) private var dismiss

    @State private var isActive = false
    @State private var phase = "Ready"
    @State private var scale: CGFloat = 1.0
    @State private var seconds = 0
    @State private var timer: Timer?

    var body: some View {
        NavigationStack {
            ZStack {
                theme.background.ignoresSafeArea()

                VStack(spacing: 18) {
                    VStack(spacing: 6) {
                        Text("Zen Station")
                            .font(.title)
                            .fontWeight(.black)
                            .foregroundColor(theme.textPrimary)
                        Text(state.isTiltLocked ? "Tilt Lock detected — reset here." : "Box breathing to reset.")
                            .font(.caption)
                            .foregroundColor(theme.textSecondary)
                    }
                    .padding(.top, 10)

                    Spacer()

                    ZStack {
                        Circle()
                            .fill(Color.novaGreen.opacity(theme.darkMode ? 0.22 : 0.18))
                            .frame(width: 260, height: 260)
                            .scaleEffect(scale)

                        Circle()
                            .fill(theme.card)
                            .frame(width: 190, height: 190)
                            .shadow(color: theme.shadow, radius: 16, x: 0, y: 8)

                        VStack(spacing: 6) {
                            Text(phase.uppercased())
                                .font(.largeTitle)
                                .fontWeight(.black)
                                .foregroundColor(.novaGreen)
                            Text(isActive ? "Tap to finish" : "Tap to start")
                                .font(.caption)
                                .foregroundColor(theme.textSecondary)
                        }
                    }
                    .onTapGesture { toggle() }

                    Spacer()

                    Button { dismiss() } label: {
                        Text("Close")
                            .fontWeight(.bold)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(theme.card)
                            .foregroundColor(theme.textPrimary)
                            .cornerRadius(16)
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border, lineWidth: 1))
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 10)
                }
                .padding(.horizontal)
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .onDisappear { stopIfNeeded() }
    }

    private func toggle() {
        if isActive {
            stopIfNeeded()
            if state.isTiltLocked { state.unlockTilt() }
            Haptics.notify(.success)
        } else {
            start()
            Haptics.play(.heavy)
        }
    }

    private func start() {
        isActive = true
        phase = "Ready"
        scale = 1.0
        seconds = 0

        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in seconds += 1 }
        cycle()
    }

    private func stopIfNeeded() {
        guard isActive else { return }
        isActive = false
        phase = "Ready"
        scale = 1.0
        timer?.invalidate()
        timer = nil
        state.addZenTime(Double(seconds))
        seconds = 0
    }

    private func cycle() {
        guard isActive else { return }

        withAnimation(.easeInOut(duration: 4)) { phase = "Inhale"; scale = 1.5 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            guard isActive else { return }
            phase = "Hold"
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                guard isActive else { return }
                withAnimation(.easeInOut(duration: 4)) { phase = "Exhale"; scale = 1.0 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                    guard isActive else { return }
                    phase = "Hold"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                        if isActive { cycle() }
                    }
                }
            }
        }
    }
}

struct LockScreenView: View {
    @EnvironmentObject var theme: AppTheme
    @EnvironmentObject var state: NovaAppState

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            VStack(spacing: 26) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 70))
                    .foregroundColor(.novaGreen)

                Text("Secure Access")
                    .font(.title3).bold()
                    .foregroundColor(theme.textPrimary)

                Button(action: { state.security.authenticate() }) {
                    Text("Unlock")
                        .bold()
                        .padding()
                        .frame(width: 220)
                        .background(theme.card)
                        .foregroundColor(theme.textPrimary)
                        .cornerRadius(16)
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border, lineWidth: 1))
                }
            }
            .padding()
        }
        .onAppear { state.security.authenticate() }
    }
}

struct LaunchScreenView: View {
    @EnvironmentObject var theme: AppTheme
    @Binding var isActive: Bool
    @State private var o = 0.0

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            VStack(spacing: 14) {
                HStack(alignment: .bottom, spacing: 8) {
                    RoundedRectangle(cornerRadius: 4).fill(Color.novaGreen).frame(width: 15, height: 40)
                    RoundedRectangle(cornerRadius: 4).fill(Color.novaGreen).frame(width: 15, height: 70)
                    RoundedRectangle(cornerRadius: 4).fill(Color.novaGreen).frame(width: 15, height: 55)
                }

                Text("NOVA OS")
                    .font(.largeTitle)
                    .fontWeight(.black)
                    .foregroundColor(theme.textPrimary)
                    .opacity(o)

                Text("OPERATING SYSTEM")
                    .font(.caption)
                    .bold()
                    .foregroundColor(.novaGreen)
                    .opacity(o)
                    .tracking(4)
            }
            .onAppear {
                withAnimation(.easeIn(duration: 0.9)) { o = 1.0 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { withAnimation { isActive = false } }
            }
        }
    }
}
