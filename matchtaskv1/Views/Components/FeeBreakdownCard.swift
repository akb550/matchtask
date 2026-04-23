import SwiftUI

// MARK: - FeeBreakdownCard
// Transparent fee breakdown shown during posting and on task detail.

struct FeeBreakdownCard: View {
    let breakdown: FeeBreakdown

    var body: some View {
        VStack(spacing: MTSpacing.md) {
            Text("Fee Breakdown")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(MTColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)

            feeRow(label: "Task Payout", amount: breakdown.providerPayout)
            feeRow(label: "MatchTask Fee (7%)", amount: breakdown.platformFee)
            feeRow(label: "Processing Fee", amount: breakdown.processingFee)

            Divider()

            HStack {
                Text("Total Charged")
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundColor(MTColor.textPrimary)
                Spacer()
                Text(breakdown.total.asCurrency)
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundColor(MTColor.primary)
            }
        }
        .padding(MTSpacing.lg)
        .mtCard()
    }

    private func feeRow(label: String, amount: Double) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundColor(MTColor.textSecondary)
            Spacer()
            Text(amount.asCurrency)
                .font(.subheadline)
                .foregroundColor(MTColor.textPrimary)
        }
    }
}

#Preview {
    FeeBreakdownCard(breakdown: FeeConfig.breakdown(providerPayout: 25.00))
        .padding()
}
