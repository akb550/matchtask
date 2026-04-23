import SwiftUI

// MARK: - ActivityView
// Money summary + custom pill segmented control + task list.
// Rule: DesignTokens, MoneySummaryView, no default segmented.

struct ActivityView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = ActivityViewModel()
    let yourTasksVM: YourTasksViewModel
    @Binding var activitySegment: ActivitySegment
    let showYourTasksPill: Bool
    let onTaskTap: (TaskItem) -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                MoneySummaryView(
                    pending: viewModel.pendingAmount,
                    released: viewModel.releasedAmount,
                    refunded: viewModel.refundedAmount
                )
                .padding(.horizontal, DesignTokens.Spacing.lg)
                .padding(.top, DesignTokens.Spacing.md)

                // Custom pill segmented control
                segmentPicker

                if viewModel.isLoading && viewModel.currentSegmentTasks.isEmpty {
                    Spacer()
                    ProgressView()
                    Spacer()
                } else if viewModel.currentSegmentTasks.isEmpty {
                    emptySegment
                } else {
                    taskList
                }
            }
            .background(DesignTokens.Colors.background)
            .navigationTitle("Activity")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if showYourTasksPill {
                    ToolbarItem(placement: .topBarTrailing) {
                        YourTasksPillBar(onTap: {
                            withAnimation(.easeInOut(duration: 0.35)) {
                                yourTasksVM.isCollapsed = false
                            }
                        }, compact: true)
                    }
                }
            }
            .navigationDestination(item: $viewModel.selectedTask) { task in
                TaskDetailView(taskId: task.id)
            }
            .refreshable {
                await loadActivity()
            }
            .task {
                await loadActivity()
            }
            .onChange(of: activitySegment) { _, newValue in
                viewModel.selectedSegment = newValue
            }
        }
    }

    private var segmentPicker: some View {
        HStack(spacing: DesignTokens.Spacing.sm) {
            ForEach(ActivitySegment.allCases, id: \.self) { segment in
                Button {
                    activitySegment = segment
                } label: {
                    Text(segment.rawValue)
                        .font(DesignTokens.Typography.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(activitySegment == segment ? .white : DesignTokens.Colors.textSecondary)
                        .padding(.horizontal, DesignTokens.Spacing.lg)
                        .padding(.vertical, DesignTokens.Spacing.sm)
                        .background(activitySegment == segment ? DesignTokens.Colors.accent : DesignTokens.Colors.cardBackground)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.horizontal, DesignTokens.Spacing.lg)
        .padding(.vertical, DesignTokens.Spacing.md)
    }

    private var taskList: some View {
        ScrollView {
            LazyVStack(spacing: DesignTokens.Spacing.sm) {
                ForEach(viewModel.currentSegmentTasks) { task in
                    Button {
                        viewModel.selectedTask = task
                    } label: {
                        ActivityListItem(
                            task: task,
                            currentUserId: appState.authUserId ?? UUID(),
                            hasPendingOffer: viewModel.offeredTaskIds.contains(task.id),
                            contextualLabel: viewModel.contextualLabel(for: task, userId: appState.authUserId ?? UUID(), hasPendingOffer: viewModel.offeredTaskIds.contains(task.id))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, DesignTokens.Spacing.lg)
            .padding(.top, DesignTokens.Spacing.sm)
            .padding(.bottom, DesignTokens.Spacing.xxl)
        }
    }

    private var emptySegment: some View {
        VStack(spacing: DesignTokens.Spacing.md) {
            Spacer()
            Image(systemName: "tray")
                .font(.system(size: 36))
                .foregroundColor(DesignTokens.Colors.muted)
            Text("No \(viewModel.selectedSegment.rawValue.lowercased()) tasks")
                .font(DesignTokens.Typography.subheadline)
                .foregroundColor(DesignTokens.Colors.textSecondary)
            Spacer()
        }
    }

    private func loadActivity() async {
        guard let userId = appState.authUserId, let token = appState.accessToken else { return }
        await viewModel.loadActivity(userId: userId, accessToken: token)
    }
}

#Preview {
    ActivityView(
        yourTasksVM: YourTasksViewModel(),
        activitySegment: .constant(.active),
        showYourTasksPill: false,
        onTaskTap: { _ in }
    )
    .environment(AppState())
}
