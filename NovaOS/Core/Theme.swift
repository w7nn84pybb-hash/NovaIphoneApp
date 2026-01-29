import SwiftUI
import UIKit
import Combine

@MainActor
final class AppTheme: ObservableObject {
    @AppStorage("APP_DARK_MODE") var darkMode: Bool = false { didSet { objectWillChange.send() } }

    var background: Color { darkMode ? Color(red: 12/255, green: 12/255, blue: 16/255) : Color.offWhite }
    var card: Color { darkMode ? Color(red: 26/255, green: 26/255, blue: 32/255) : .white }
    var textPrimary: Color { darkMode ? .white : .black }
    var textSecondary: Color { darkMode ? .white.opacity(0.70) : .gray }
    var border: Color { darkMode ? .white.opacity(0.12) : .black.opacity(0.06) }
    var shadow: Color { darkMode ? .black.opacity(0.35) : .black.opacity(0.08) }
    var fieldFill: Color { darkMode ? .white.opacity(0.06) : .black.opacity(0.04) }
}

extension Color {
    static let novaGreen  = Color(red: 0/255, green: 230/255, blue: 118/255)
    static let novaRed    = Color(red: 255/255, green: 59/255, blue: 48/255)
    static let novaPurple = Color(red: 140/255, green: 82/255, blue: 255/255)
    static let novaGold   = Color(red: 255/255, green: 205/255, blue: 0/255)
    static let zenTeal    = Color(red: 100/255, green: 210/255, blue: 255/255)
    static let offWhite   = Color(red: 248/255, green: 249/255, blue: 253/255)

    static let primaryGradient = LinearGradient(
        colors: [Color(hex: "00C853"), Color(hex: "64DD17")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default: (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(.sRGB,
                  red: Double(r) / 255,
                  green: Double(g) / 255,
                  blue: Double(b) / 255,
                  opacity: Double(a) / 255)
    }
}

func money(_ value: Double) -> String {
    let sign = value < 0 ? "-" : ""
    return "\(sign)$\(String(format: "%.2f", abs(value)))"
}

final class Haptics {
    static func play(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
    static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }
}

struct GlossyCard: ViewModifier {
    @EnvironmentObject var theme: AppTheme
    func body(content: Content) -> some View {
        content
            .background(theme.card)
            .cornerRadius(20)
            .shadow(color: theme.shadow, radius: 12, x: 0, y: 6)
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(theme.border, lineWidth: 1))
    }
}

struct NovaBadge: View {
    @EnvironmentObject var theme: AppTheme
    let text: String
    let color: Color

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .bold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(theme.darkMode ? 0.20 : 0.12))
            .foregroundColor(color)
            .cornerRadius(8)
    }
}
