import SwiftUI

// MARK: - ActivityListItem
// Custom card style for activity task list. Status chip, role, payout.
// Rule: DesignTokens, StatusChipView.

struct ActivityListItem: View {
    let task: TaskItem
    let currentUserId: UUID
    var hasPendingOffer: Bool = false

    /// Contextual label — no static role tags. Passed from parent (ActivityViewModel).
    let contextualLabel: String

    private var amount: String {
        if task.creatorId == currentUserId {
            return task.feeBreakdown.total.asCurrency
        }
        return task.providerPayout.asCurrency
    }

    private var isAccepted: Bool {
        task.state == .accepted || task.state == .proofSubmitted || task.state == .pendingConfirmation
    }

    var body: some View {
        HStack(spacing: DesignTokens.Spacing.md) {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs) {
                Text(task.title)
                    .font(DesignTokens.Typography.headline)
                    .foregroundColor(DesignTokens.Colors.textPrimary)
                    .lineLimit(1)

                HStack(spacing: DesignTokens.Spacing.sm) {
                    Text(contextualLabel)
                        .font(DesignTokens.Typography.caption)
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                    Text(task.updatedAt, style: .relative)
                        .font(DesignTokens.Typography.caption)
                        .foregroundColor(DesignTokens.Colors.textTertiary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: DesignTokens.Spacing.xxs) {
                Text(amount)
                    .font(DesignTokens.Typography.headline)
                    .foregroundColor(DesignTokens.Colors.accent)
                StatusChipView(state: task.state, displayOverride: hasPendingOffer ? "Offered" : nil)
            }
        }
        .padding(DesignTokens.Spacing.lg)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.card))
        .shadow(color: DesignTokens.Shadow.card().color, radius: 6, x: 0, y: 2)
    }

    private var cardBackground: Color {
        if isAccepted {
            return DesignTokens.Colors.successSubtle.opacity(0.5)
        }
        return DesignTokens.Colors.cardBackground
    }
}
