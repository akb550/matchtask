import SwiftUI

// MARK: - NotificationsView
// Notifications tab: task accepted, proof submitted, dispute, etc.
// Custom card style, filters: All / Action Needed.
// Rule: DesignTokens.

struct NotificationsView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = NotificationsViewModel()
    @State private var selectedTaskForNav: TaskIdWrapper?
    let yourTasksVM: YourTasksViewModel
    let showYourTasksPill: Bool
    let onTaskTap: (TaskItem) -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Filter pills
                HStack(spacing: DesignTokens.Spacing.sm) {
                    filterPill("All", selected: viewModel.filterAll) {
                        viewModel.filterAll = true
                        viewModel.applyFilter()
                    }
                    filterPill("Action Needed", selected: !viewModel.filterAll) {
                        viewModel.filterAll = false
                        viewModel.applyFilter()
                    }
                    Spacer()
                }
                .padding(.horizontal, DesignTokens.Spacing.lg)
                .padding(.vertical, DesignTokens.Spacing.md)

                // List
                if viewModel.isLoading && viewModel.filteredNotifications.isEmpty {
                    Spacer()
                    ProgressView()
                    Spacer()
                } else if viewModel.filteredNotifications.isEmpty {
                    emptyState
                } else {
                    notificationList
                }
            }
            .background(DesignTokens.Colors.background)
            .navigationTitle("Notifications")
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
            .navigationDestination(item: $selectedTaskForNav) { wrapper in
                TaskDetailView(taskId: wrapper.id)
            }
            .refreshable {
                await loadNotifications()
            }
            .task {
                await loadNotifications()
            }
        }
    }

    private func filterPill(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(DesignTokens.Typography.caption)
                .fontWeight(.semibold)
                .foregroundColor(selected ? .white : DesignTokens.Colors.textSecondary)
                .padding(.horizontal, DesignTokens.Spacing.lg)
                .padding(.vertical, DesignTokens.Spacing.sm)
                .background(selected ? DesignTokens.Colors.accent : DesignTokens.Colors.cardBackground)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var notificationList: some View {
        ScrollView {
            LazyVStack(spacing: DesignTokens.Spacing.sm) {
                ForEach(viewModel.filteredNotifications) { notif in
                    NotificationCardView(notification: notif) {
                        selectedTaskForNav = TaskIdWrapper(id: notif.taskId)
                    }
                }
            }
            .padding(.horizontal, DesignTokens.Spacing.lg)
            .padding(.bottom, DesignTokens.Spacing.xxl)
        }
    }

    private var emptyState: some View {
        VStack(spacing: DesignTokens.Spacing.md) {
            Spacer()
            Image(systemName: "bell.slash")
                .font(.system(size: 48))
                .foregroundColor(DesignTokens.Colors.muted)
            Text("No notifications")
                .font(DesignTokens.Typography.subheadline)
                .foregroundColor(DesignTokens.Colors.textSecondary)
            Spacer()
        }
    }

    private func loadNotifications() async {
        guard let userId = appState.authUserId, let token = appState.accessToken else { return }
        await viewModel.loadNotifications(userId: userId, accessToken: token)
    }
}

// MARK: - NotificationCardView

struct NotificationCardView: View {
    let notification: AppNotification
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: DesignTokens.Spacing.md) {
                // Status icon
                Image(systemName: iconForType(notification.type))
                    .font(.system(size: 24))
                    .foregroundColor(colorForType(notification.type))
                    .frame(width: 44, height: 44)
                    .background(colorForType(notification.type).opacity(0.15))
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs) {
                    Text(notification.displayTitle)
                        .font(DesignTokens.Typography.headline)
                        .foregroundColor(DesignTokens.Colors.textPrimary)
                    Text(notification.taskTitle)
                        .font(DesignTokens.Typography.subheadline)
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                        .lineLimit(1)
                    Text(notification.createdAt, style: .relative)
                        .font(DesignTokens.Typography.caption)
                        .foregroundColor(DesignTokens.Colors.textTertiary)
                }
                Spacer()
                if notification.requiresAction {
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundColor(DesignTokens.Colors.muted)
                }
            }
            .padding(DesignTokens.Spacing.lg)
            .background(DesignTokens.Colors.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.card))
            .shadow(color: DesignTokens.Shadow.card().color, radius: 6, x: 0, y: 2)
        }
        .buttonStyle(.plain)
    }

    private func iconForType(_ type: AppNotification.NotificationType) -> String {
        switch type {
        case .taskAccepted: return "checkmark.circle.fill"
        case .offerReceived: return "envelope.fill"
        case .proofSubmitted: return "photo.fill"
        case .disputeOpened: return "exclamationmark.triangle.fill"
        case .disputeResolved: return "checkmark.shield.fill"
        case .deadlineWarning: return "clock.fill"
        case .fundsReleased: return "dollarsign.circle.fill"
        }
    }

    private func colorForType(_ type: AppNotification.NotificationType) -> Color {
        switch type {
        case .taskAccepted, .fundsReleased: return DesignTokens.Colors.success
        case .offerReceived, .proofSubmitted: return DesignTokens.Colors.accent
        case .disputeOpened: return DesignTokens.Colors.error
        case .disputeResolved: return DesignTokens.Colors.success
        case .deadlineWarning: return DesignTokens.Colors.warning
        }
    }
}

// MARK: - TaskIdWrapper (for navigationDestination)
// Hashable required by navigationDestination(item:destination:).

struct TaskIdWrapper: Identifiable, Hashable {
    let id: UUID
}
