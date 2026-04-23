import SwiftUI

// MARK: - YourTasksPillBar
// Collapsed "Your Tasks" as a pill. compact=true for Activity/Notifications/Profile (shorter, no title overlap).
// Rule: DesignTokens.

struct YourTasksPillBar: View {
    let onTap: () -> Void
    /// When true: shorter pill for pages with nav title (Activity, Notifications, Profile).
    var compact: Bool = false

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: DesignTokens.Spacing.sm) {
                Text("Your Tasks")
                    .font(DesignTokens.Typography.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(DesignTokens.Colors.textPrimary)
                    .lineLimit(1)
                Image(systemName: "chevron.up")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(DesignTokens.Colors.muted)
            }
            .padding(.horizontal, compact ? DesignTokens.Spacing.lg : DesignTokens.Spacing.xxl)
            .padding(.vertical, DesignTokens.Spacing.sm)
            .frame(minWidth: compact ? 130 : 200, alignment: .leading)
            .background(DesignTokens.Colors.cardBackground)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
