import SwiftUI

// MARK: - StatusBadge
// Color-coded status indicator for task state.

struct StatusBadge: View {
    let state: TaskState

    var body: some View {
        Text(state.displayLabel)
            .font(.caption)
            .fontWeight(.medium)
            .foregroundColor(badgeColor)
            .padding(.horizontal, MTSpacing.sm)
            .padding(.vertical, MTSpacing.xxs)
            .background(badgeColor.opacity(0.12))
            .clipShape(Capsule())
    }

    private var badgeColor: Color {
        switch state {
        case .posted:
            return MTColor.primary
        case .accepted:
            return MTColor.primary
        case .proofSubmitted, .pendingConfirmation:
            return MTColor.warning
        case .completed, .fundsReleased:
            return MTColor.success
        case .cancelled, .refunded:
            return MTColor.textSecondary
        case .disputed:
            return MTColor.error
        case .resolved:
            return MTColor.success
        }
    }
}

#Preview {
    VStack(spacing: 8) {
        ForEach(TaskState.allCases, id: \.self) { state in
            StatusBadge(state: state)
        }
    }
}
