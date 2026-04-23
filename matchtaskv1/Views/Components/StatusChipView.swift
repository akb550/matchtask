import SwiftUI

// MARK: - StatusChipView
// Color-coded state badges. Consistent sizing, rounded capsule.
// Rule: Centralize status display.

struct StatusChipView: View {
    let state: TaskState
    /// When set, shows this label instead of state.displayLabel (e.g. "Offered" for pending offer)
    var displayOverride: String? = nil

    var body: some View {
        Text(displayOverride ?? state.displayLabel)
            .font(DesignTokens.Typography.caption)
            .fontWeight(.semibold)
            .foregroundColor(foregroundColor)
            .padding(.horizontal, DesignTokens.Spacing.sm)
            .padding(.vertical, DesignTokens.Spacing.xxs)
            .background(backgroundColor)
            .clipShape(Capsule())
    }

    private var foregroundColor: Color {
        if displayOverride == "Offered" {
            return DesignTokens.Colors.warning
        }
        switch state {
        case .posted:
            return DesignTokens.Colors.accent
        case .accepted:
            return DesignTokens.Colors.accent
        case .proofSubmitted, .pendingConfirmation:
            return DesignTokens.Colors.warning
        case .completed, .fundsReleased:
            return DesignTokens.Colors.success
        case .cancelled, .refunded:
            return DesignTokens.Colors.textSecondary
        case .disputed:
            return DesignTokens.Colors.error
        case .resolved:
            return DesignTokens.Colors.success
        }
    }

    private var backgroundColor: Color {
        if displayOverride == "Offered" {
            return DesignTokens.Colors.warningSubtle
        }
        switch state {
        case .posted, .accepted:
            return DesignTokens.Colors.accent.opacity(0.15)
        case .proofSubmitted, .pendingConfirmation:
            return DesignTokens.Colors.warningSubtle
        case .completed, .fundsReleased, .resolved:
            return DesignTokens.Colors.successSubtle
        case .cancelled, .refunded:
            return DesignTokens.Colors.mutedLight.opacity(0.3)
        case .disputed:
            return DesignTokens.Colors.errorSubtle
        }
    }
}

#Preview {
    VStack(spacing: 12) {
        ForEach(TaskState.allCases, id: \.self) { state in
            StatusChipView(state: state)
        }
    }
    .padding()
}
