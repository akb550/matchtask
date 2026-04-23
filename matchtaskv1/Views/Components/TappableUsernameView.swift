import SwiftUI

// MARK: - TappableUsernameView
// Username with subtle outline; tap opens profile. Used for creator/provider names in task viewer.
// Rule: DesignTokens.

struct TappableUsernameView: View {
    let displayName: String
    let userId: UUID
    let taskId: UUID?
    let onTap: (UUID, UUID?) -> Void

    var body: some View {
        Button {
            onTap(userId, taskId)
        } label: {
            Text(displayName)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(DesignTokens.Colors.textPrimary)
                .padding(.horizontal, DesignTokens.Spacing.sm)
                .padding(.vertical, DesignTokens.Spacing.xxs)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(DesignTokens.Colors.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}
