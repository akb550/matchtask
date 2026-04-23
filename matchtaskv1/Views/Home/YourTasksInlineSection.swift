import SwiftUI

// MARK: - YourTasksInlineSection
// Your Tasks section integrated into homepage when at top (not floating).
// Same content as expanded floating view: stacked cards with collapse.

struct YourTasksInlineSection: View {
    @Bindable var viewModel: YourTasksViewModel
    let currentUserId: UUID
    /// task: tapped task, tasks: full list for carousel swipe
    let onTaskTap: (TaskItem, [TaskItem]) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Your Tasks")
                    .font(DesignTokens.Typography.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(DesignTokens.Colors.textPrimary)
                Spacer()
            }
            .padding(.horizontal, DesignTokens.Spacing.lg)
            .padding(.bottom, DesignTokens.Spacing.sm)

            ForEach(viewModel.tasks) { task in
                let tasks = viewModel.tasks.sorted { $0.completeByDeadline < $1.completeByDeadline }
                Button {
                    onTaskTap(task, tasks)
                } label: {
                    TaskCardView(
                        task: task,
                        mode: .yourTasks,
                        role: viewModel.contextualLabel(for: task, userId: currentUserId, hasPendingOffer: viewModel.offeredTaskIds.contains(task.id)),
                        hasPendingOffer: viewModel.offeredTaskIds.contains(task.id),
                        onTap: { onTaskTap(task, tasks) }
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.lg)
        .padding(.top, DesignTokens.Spacing.sm)
        .padding(.bottom, DesignTokens.Spacing.md)
        .background(DesignTokens.Colors.cardBackground.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.card))
        .shadow(color: DesignTokens.Shadow.elevated().color, radius: DesignTokens.Shadow.elevated().radius, x: 0, y: 4)
        .padding(.horizontal, DesignTokens.Spacing.lg)
        .padding(.bottom, DesignTokens.Spacing.md)
    }
}
