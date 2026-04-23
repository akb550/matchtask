import SwiftUI

// MARK: - TaskPayoutView
// Displays task payout. When task had an accepted offer: new price (box) on top, original (strikethrough) below.
// Rule: DesignTokens.

struct TaskPayoutView: View {
    let task: TaskItem
    var font: Font
    var fontWeight: Font.Weight
    var priceColor: Color
    var alwaysShowBox: Bool

    init(
        task: TaskItem,
        font: Font = .title3,
        fontWeight: Font.Weight = .bold,
        priceColor: Color = MTColor.primary,
        alwaysShowBox: Bool = false
    ) {
        self.task = task
        self.font = font
        self.fontWeight = fontWeight
        self.priceColor = priceColor
        self.alwaysShowBox = alwaysShowBox
    }

    /// New price (accepted offer) on top with box; original below with strikethrough
    private var hasAcceptedOffer: Bool { task.hasAcceptedOffer }
    private var originalPrice: Double? { task.listedPayout }
    private var showBox: Bool { hasAcceptedOffer || alwaysShowBox }

    var body: some View {
        // When strikethrough original price is shown, align to trailing so it sits more to the right
        VStack(alignment: hasAcceptedOffer ? .trailing : .leading, spacing: DesignTokens.Spacing.xxs) {
            // New/current price — box when accepted offer or alwaysShowBox
            if showBox {
                Text(task.providerPayout.asCurrency)
                    .font(font)
                    .fontWeight(fontWeight)
                    .foregroundColor(priceColor)
                    .padding(.horizontal, DesignTokens.Spacing.sm)
                    .padding(.vertical, DesignTokens.Spacing.xxs)
                    .background(DesignTokens.Colors.cardBackground.opacity(0.6))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(priceColor.opacity(0.5), lineWidth: 1)
                    )
            } else {
                Text(task.providerPayout.asCurrency)
                    .font(font)
                    .fontWeight(fontWeight)
                    .foregroundColor(priceColor)
            }

            // Original price below (strikethrough) when accepted offer
            if hasAcceptedOffer, let original = originalPrice {
                Text(original.asCurrency)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(DesignTokens.Colors.textSecondary)
                    .strikethrough(true, color: DesignTokens.Colors.textSecondary)
            }
        }
    }
}
