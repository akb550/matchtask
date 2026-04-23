import SwiftUI

// MARK: - MoneyStatusSection
// Displays pending, released, and refunded money amounts at the top of Activity.

struct MoneyStatusSection: View {
    let pending: Double
    let released: Double
    let refunded: Double

    var body: some View {
        HStack(spacing: 0) {
            moneyColumn(label: "Pending", amount: pending, color: MTColor.warning)
            divider
            moneyColumn(label: "Released", amount: released, color: MTColor.success)
            divider
            moneyColumn(label: "Refunded", amount: refunded, color: MTColor.textSecondary)
        }
        .padding(.vertical, MTSpacing.lg)
        .background(MTColor.cardBackground)
        .shadow(color: .black.opacity(0.04), radius: 4, x: 0, y: 2)
    }

    private func moneyColumn(label: String, amount: Double, color: Color) -> some View {
        VStack(spacing: MTSpacing.xs) {
            Text(amount.asCurrency)
                .font(.headline)
                .fontWeight(.bold)
                .foregroundColor(color)
            Text(label)
                .font(.caption)
                .foregroundColor(MTColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var divider: some View {
        Rectangle()
            .fill(MTColor.separator)
            .frame(width: 1, height: 40)
    }
}

#Preview {
    MoneyStatusSection(pending: 45.00, released: 120.50, refunded: 12.00)
}
