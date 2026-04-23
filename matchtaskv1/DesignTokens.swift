import SwiftUI

// MARK: - DesignTokens
// Centralized design system: deep navy primary, electric blue accent.
// Replaces default Apple styling. Rule: Keep codebase organized.

enum DesignTokens {

    // MARK: - Colors
    enum Colors {
        /// Deep navy — primary brand, tab bar, headers
        static let primary = Color(hex: "0A1628")
        static let primaryLight = Color(hex: "1A2D4A")

        /// Electric blue — accent, selected states, CTAs
        static let accent = Color(hex: "3B82F6")
        static let accentLight = Color(hex: "60A5FA")

        /// Muted gray — unselected icons, secondary text
        static let muted = Color(hex: "6B7280")
        static let mutedLight = Color(hex: "9CA3AF")

        /// Semantic
        static let success = Color(hex: "10B981")
        static let successSubtle = Color(hex: "D1FAE5")
        static let warning = Color(hex: "F59E0B")
        static let warningSubtle = Color(hex: "FEF3C7")
        static let error = Color(hex: "EF4444")
        static let errorSubtle = Color(hex: "FEE2E2")

        /// Backgrounds
        static let background = Color(hex: "F1F5F9")
        static let cardBackground = Color.white
        static let overlay = Color.black.opacity(0.4)

        /// Text
        static let textPrimary = Color(hex: "0F172A")
        static let textSecondary = Color(hex: "64748B")
        static let textTertiary = Color(hex: "94A3B8")

        /// Borders
        static let border = Color(hex: "E2E8F0")
        static let separator = Color(hex: "E2E8F0")
    }

    // MARK: - Corner Radius
    enum Radius {
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let card: CGFloat = 16
        static let lg: CGFloat = 16
        static let xl: CGFloat = 20
        static let pill: CGFloat = 100
    }

    // MARK: - Spacing Scale
    enum Spacing {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 20
        static let xxl: CGFloat = 24
        static let xxxl: CGFloat = 32
    }

    // MARK: - Shadows
    enum Shadow {
        static func card() -> (color: Color, radius: CGFloat, x: CGFloat, y: CGFloat) {
            (Color.black.opacity(0.08), 12, 0, 4)
        }
        static func elevated() -> (color: Color, radius: CGFloat, x: CGFloat, y: CGFloat) {
            (Color.black.opacity(0.12), 20, 0, 8)
        }
        static func tabBar() -> (color: Color, radius: CGFloat, x: CGFloat, y: CGFloat) {
            (Color.black.opacity(0.06), 8, 0, -2)
        }
    }

    // MARK: - Typography
    enum Typography {
        static let largeTitle = Font.system(size: 28, weight: .bold)
        static let title = Font.system(size: 22, weight: .semibold)
        static let title2 = Font.system(size: 20, weight: .semibold)
        static let title3 = Font.system(size: 18, weight: .semibold)
        static let headline = Font.system(size: 17, weight: .semibold)
        static let body = Font.system(size: 16, weight: .regular)
        static let callout = Font.system(size: 15, weight: .regular)
        static let subheadline = Font.system(size: 14, weight: .regular)
        static let footnote = Font.system(size: 13, weight: .regular)
        static let caption = Font.system(size: 12, weight: .medium)
        static let caption2 = Font.system(size: 11, weight: .medium)
    }
}

// MARK: - View Modifiers (Design System)

struct DTCardStyle: ViewModifier {
    func body(content: Content) -> some View {
        let s = DesignTokens.Shadow.card()
        content
            .background(DesignTokens.Colors.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.card))
            .shadow(color: s.color, radius: s.radius, x: s.x, y: s.y)
    }
}

struct DTElevatedCardStyle: ViewModifier {
    func body(content: Content) -> some View {
        let s = DesignTokens.Shadow.elevated()
        content
            .background(DesignTokens.Colors.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.card))
            .shadow(color: s.color, radius: s.radius, x: s.x, y: s.y)
    }
}

extension View {
    /// Standard card with subtle shadow
    func dtCard() -> some View {
        modifier(DTCardStyle())
    }
    /// Elevated card for modals
    func dtElevatedCard() -> some View {
        modifier(DTElevatedCardStyle())
    }
}
