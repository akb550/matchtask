import SwiftUI

// MARK: - MatchTask Design System
// Centralized theme for colors, typography, spacing, and card styles.
// "Uber + Stripe dashboard + Apple-native simplicity"

enum MTColor {
    // Primary action color — electric blue
    static let primary = Color(hex: "007AFF")
    static let primaryDark = Color(hex: "0056CC")

    // Semantic colors
    static let success = Color(hex: "34C759")
    static let warning = Color(hex: "FF9500")
    static let error = Color(hex: "FF3B30")

    // Backgrounds
    static let background = Color(hex: "F8F9FA")
    static let cardBackground = Color.white
    static let secondaryBackground = Color(hex: "F2F2F7")

    // Text
    static let textPrimary = Color(hex: "1C1C1E")
    static let textSecondary = Color(hex: "8E8E93")
    static let textTertiary = Color(hex: "AEAEB2")

    // Borders & separators
    static let separator = Color(hex: "E5E5EA")
    static let border = Color(hex: "D1D1D6")
}

enum MTSpacing {
    static let xxs: CGFloat = 2
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 20
    static let xxl: CGFloat = 24
    static let xxxl: CGFloat = 32
}

enum MTRadius {
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let card: CGFloat = 14
    static let lg: CGFloat = 16
    static let xl: CGFloat = 20
    static let full: CGFloat = 100
}

// MARK: - Card Style Modifier

struct MTCardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(MTColor.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: MTRadius.card))
            .shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 2)
    }
}

extension View {
    func mtCard() -> some View {
        modifier(MTCardStyle())
    }
}

// MARK: - Color Hex Initializer

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 6:
            (a, r, g, b) = (255, (int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = ((int >> 24) & 0xFF, (int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
