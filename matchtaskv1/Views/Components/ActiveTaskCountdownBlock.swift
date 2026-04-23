import SwiftUI
import Combine

// MARK: - ActiveTaskCountdownBlock
// Countdown for active tasks: "Xh Xm left", "Due at [time]".
// Subtle urgency color shift if < 2h. Updates smoothly. No percentage bar.

struct ActiveTaskCountdownBlock: View {
    let deadline: Date

    @State private var timeRemaining: String = ""
    @State private var isUrgent: Bool = false

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: DesignTokens.Spacing.lg) {
            Image(systemName: "clock")
                .font(.title3)
                .foregroundColor(isUrgent ? DesignTokens.Colors.warning : DesignTokens.Colors.textSecondary)
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs) {
                Text(timeRemaining)
                    .font(DesignTokens.Typography.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(isUrgent ? DesignTokens.Colors.warning : DesignTokens.Colors.textPrimary)
                Text("Due at \(deadline.dueAtString)")
                    .font(DesignTokens.Typography.caption)
                    .foregroundColor(DesignTokens.Colors.textSecondary)
            }
            Spacer()
        }
        .padding(DesignTokens.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isUrgent ? DesignTokens.Colors.warningSubtle : DesignTokens.Colors.background)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(
                    isUrgent ? DesignTokens.Colors.warning.opacity(0.3) : DesignTokens.Colors.border.opacity(0.5),
                    lineWidth: 1
                )
        )
        .onAppear { updateTime() }
        .onReceive(timer) { _ in updateTime() }
    }

    private func updateTime() {
        timeRemaining = deadline.timeRemainingString()
        isUrgent = deadline.isWithinTwoHours && !deadline.isExpired
    }
}
