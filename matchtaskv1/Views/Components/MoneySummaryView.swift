import SwiftUI

// MARK: - MoneySummaryView
// Dashboard-style card: Pending / Released / Refunded.
// Styled numbers with color coding. Rule: DesignTokens.

struct MoneySummaryView: View {
    let pending: Double
    let released: Double
    let refunded: Double

    var body: some View {
        HStack(spacing: 0) {
            moneyColumn(label: "Pending", amount: pending, color: DesignTokens.Colors.warning)
            divider
            moneyColumn(label: "Released", amount: released, color: DesignTokens.Colors.success)
            divider
            moneyColumn(label: "Refunded", amount: refunded, color: DesignTokens.Colors.textSecondary)
        }
        .padding(.vertical, DesignTokens.Spacing.lg)
        .padding(.horizontal, DesignTokens.Spacing.lg)
        .background(DesignTokens.Colors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.card))
        .overlay(
            RoundedRectangle(cornerRadius: DesignTokens.Radius.card)
                .stroke(DesignTokens.Colors.border, lineWidth: 1)
        )
        .shadow(color: DesignTokens.Shadow.card().color, radius: DesignTokens.Shadow.card().radius, x: 0, y: 4)
    }

    private func moneyColumn(label: String, amount: Double, color: Color) -> some View {
        VStack(spacing: DesignTokens.Spacing.xs) {
            Text(amount.asCurrency)
                .font(DesignTokens.Typography.title3)
                .fontWeight(.bold)
                .foregroundColor(color)
            Text(label)
                .font(DesignTokens.Typography.caption)
                .foregroundColor(DesignTokens.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var divider: some View {
        Rectangle()
            .fill(DesignTokens.Colors.separator)
            .frame(width: 1, height: 44)
    }
}

#Preview {
    MoneySummaryView(pending: 45.00, released: 120.50, refunded: 12.00)
        .padding()
}
