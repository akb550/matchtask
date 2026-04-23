import SwiftUI
import os

// MARK: - OfferListView
// Creator views and accepts/declines offers on their task.
// Rule: Callbacks ensure buttons work and UI refreshes after actions.

struct OfferListView: View {
    let offers: [Offer]
    let task: TaskItem
    let onAcceptOffer: (Offer) async -> Void
    let onDeclineOffer: (Offer) async -> Void

    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(alignment: .leading, spacing: MTSpacing.md) {
            Text("Offers (\(offers.count))")
                .font(.headline)
                .foregroundColor(MTColor.textPrimary)
                .padding(.horizontal, MTSpacing.lg)

            ForEach(offers) { offer in
                offerCard(offer)
            }
        }
    }

    private func offerCard(_ offer: Offer) -> some View {
        VStack(alignment: .leading, spacing: MTSpacing.sm) {
            // Provider info + amount
            HStack {
                VStack(alignment: .leading, spacing: MTSpacing.xxs) {
                    Text(offer.providerDisplayName ?? "Offer from")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(MTColor.textPrimary)

                    if let rep = offer.providerReputation {
                        HStack(spacing: MTSpacing.xs) {
                            Image(systemName: "star.fill")
                                .font(.caption2)
                                .foregroundColor(MTColor.warning)
                            Text("\(Int(rep))/100")
                                .font(.caption)
                                .foregroundColor(MTColor.textSecondary)
                        }
                    }
                }

                Spacer()

                Text(offer.amount.asCurrency)
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(MTColor.primary)
            }

            // Message
            if let message = offer.message {
                Text(message)
                    .font(.caption)
                    .foregroundColor(MTColor.textSecondary)
            }

            // Actions (only for pending offers)
            // Rule: contentShape + buttonStyle ensure taps register (fixes carousel/scroll hit-testing)
            if offer.status == .pending {
                HStack(spacing: MTSpacing.md) {
                    Button {
                        Task { await onAcceptOffer(offer) }
                    } label: {
                        Text("Accept")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .contentShape(Rectangle())
                            .background(MTColor.primary)
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: MTRadius.sm))
                    }
                    .buttonStyle(.plain)

                    Button {
                        Task { await onDeclineOffer(offer) }
                    } label: {
                        Text("Decline")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .contentShape(Rectangle())
                            .foregroundColor(MTColor.textSecondary)
                            .overlay(RoundedRectangle(cornerRadius: MTRadius.sm).stroke(MTColor.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            } else {
                // Show status badge
                Text(offer.status.displayLabel)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(offer.status == .accepted ? MTColor.success : MTColor.textTertiary)
            }
        }
        .padding(MTSpacing.lg)
        .mtCard()
        .padding(.horizontal, MTSpacing.lg)
    }

}
