import SwiftUI

// MARK: - StageTrackerView
// Horizontal stage progress: Accepted → In Progress → Proof Submitted → Completed.
// Completed filled, current highlighted, future outlined. Connected by thin line.
// Rule: Clean, minimal — no cartoonish icons.

enum TaskExecutionStage: Int, CaseIterable {
    case accepted = 0
    case inProgress = 1
    case proofSubmitted = 2
    case completed = 3

    var label: String {
        switch self {
        case .accepted: return "Accepted"
        case .inProgress: return "In Progress"
        case .proofSubmitted: return "Proof Submitted"
        case .completed: return "Completed"
        }
    }

    /// Maps TaskState to current stage index
    static func currentStage(for state: TaskState) -> Int {
        switch state {
        case .accepted: return 1 // In Progress
        case .proofSubmitted, .pendingConfirmation: return 2 // Proof Submitted
        case .completed, .fundsReleased: return 3 // Completed
        case .disputed, .resolved, .refunded: return 2 // Stuck at Proof Submitted
        default: return 0
        }
    }
}

struct StageTrackerView: View {
    let taskState: TaskState

    private var currentIndex: Int {
        TaskExecutionStage.currentStage(for: taskState)
    }

    private let circleSize: CGFloat = 24
    private let lineHeight: CGFloat = 2
    var body: some View {
        VStack(spacing: DesignTokens.Spacing.xs) {
            // Row 1: circles + lines — fixed height so all circles align; lines connect at edges
            HStack(alignment: .center, spacing: 0) {
                ForEach(Array(TaskExecutionStage.allCases.enumerated()), id: \.offset) { index, stage in
                    if index > 0 {
                        Rectangle()
                            .fill(segmentColor(for: index - 1))
                            .frame(height: lineHeight)
                            .frame(maxWidth: .infinity)
                            .frame(height: circleSize)
                    }

                    circleNode(index: index)
                        .frame(width: circleSize, height: circleSize)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: circleSize)

            // Row 2: labels — same column structure; wider columns so text fits (1 line when possible)
            HStack(spacing: 0) {
                ForEach(Array(TaskExecutionStage.allCases.enumerated()), id: \.offset) { index, stage in
                    if index > 0 {
                        Color.clear.frame(maxWidth: .infinity)
                    }

                    Text(stage.label)
                        .font(DesignTokens.Typography.caption2)
                        .foregroundColor(index == currentIndex ? DesignTokens.Colors.textPrimary : DesignTokens.Colors.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.sm)
    }

    private func circleNode(index: Int) -> some View {
        let isCompleted = index < currentIndex
        let isCurrent = index == currentIndex

        return ZStack {
            Circle()
                .fill(isCompleted ? DesignTokens.Colors.success : Color.clear)
                .frame(width: circleSize, height: circleSize)

            Circle()
                .strokeBorder(
                    isCurrent ? DesignTokens.Colors.success : DesignTokens.Colors.border,
                    lineWidth: isCurrent ? 2.5 : 1.5
                )
                .frame(width: circleSize, height: circleSize)

            if isCompleted {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
            }
        }
    }

    private func segmentColor(for segmentIndex: Int) -> Color {
        // Segment 0: between circle 0 and 1; segment 1: between 1 and 2; segment 2: between 2 and 3
        if segmentIndex + 1 <= currentIndex {
            return DesignTokens.Colors.success
        }
        return DesignTokens.Colors.border
    }
}
