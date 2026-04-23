import SwiftUI

// MARK: - HomeFeedView
// Main feed. Your Tasks: inline at top when not scrolled, floating when scrolled.
// Collapsed floating = pill in toolbar (left of work mode/filter).
// User's posted tasks excluded from feed — Your Tasks only.
// Rule: DesignTokens.

struct HomeFeedView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = FeedViewModel()
    @State private var taskIdForNav: TaskIdWrapper?
    @State private var scrollOffset: CGFloat = 0
    let yourTasksVM: YourTasksViewModel
    @Binding var taskIdToOpen: UUID?
    @Binding var yourTasksCarouselToOpen: YourTasksCarouselContext?
    @Binding var showFloatingYourTasks: Bool
    let selectedTab: AppTab
    let showYourTasksPill: Bool

    private let scrollThreshold: CGFloat = 80

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 0) {
                    // MatchTask title — at top of scroll content, scrolls away when scrolling down
                    Text("MatchTask")
                        .font(DesignTokens.Typography.title)
                        .fontWeight(.bold)
                        .foregroundColor(DesignTokens.Colors.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, DesignTokens.Spacing.lg)
                        .padding(.top, DesignTokens.Spacing.md)
                        .padding(.bottom, DesignTokens.Spacing.sm)

                    // Inline Your Tasks at top — only when not scrolled, and not on Post tab
                    if selectedTab != .post && !yourTasksVM.tasks.isEmpty && !showFloatingYourTasks {
                        YourTasksInlineSection(
                            viewModel: yourTasksVM,
                            currentUserId: appState.authUserId ?? UUID(),
                            onTaskTap: { task, tasks in
                                yourTasksCarouselToOpen = YourTasksCarouselContext(tasks: tasks, selectedTaskId: task.id)
                                taskIdToOpen = nil
                            }
                        )
                    }

                    // Feed content
                    if viewModel.workModeEnabled {
                        WorkModeBanner()
                    }

                    if viewModel.isLoading && viewModel.tasks.isEmpty {
                        loadingState
                    } else if viewModel.tasks.isEmpty {
                        emptyState
                    } else {
                        taskList
                    }
                }
                .background(
                    GeometryReader { geo in
                        Color.clear
                            .preference(key: ScrollOffsetKey.self, value: geo.frame(in: .named("scroll")).minY)
                    }
                )
            }
            .scrollIndicators(.visible, axes: .vertical)
            .coordinateSpace(name: "scroll")
            .onPreferenceChange(ScrollOffsetKey.self) { value in
                let offset = value ?? 0
                scrollOffset = offset
                withAnimation(.easeInOut(duration: 0.2)) {
                    showFloatingYourTasks = offset < -scrollThreshold
                }
            }
            .background(DesignTokens.Colors.background)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // Your Tasks pill — leading (left) on Home. Only add when shown to avoid blank space.
                if showYourTasksPill {
                    ToolbarItem(placement: .topBarLeading) {
                        YourTasksPillBar(onTap: {
                            withAnimation(.easeInOut(duration: 0.35)) {
                                yourTasksVM.isCollapsed = false
                            }
                        })
                    }
                }
                // Work mode + filter — trailing, pill outline (same style as Your Tasks)
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: DesignTokens.Spacing.sm) {
                        Button {
                            viewModel.workModeEnabled.toggle()
                            Task { await refreshFeed() }
                        } label: {
                            Image(systemName: viewModel.workModeEnabled ? "bolt.fill" : "bolt")
                                .foregroundColor(viewModel.workModeEnabled ? DesignTokens.Colors.warning : DesignTokens.Colors.textSecondary)
                        }
                        Button {
                            viewModel.showFilters = true
                        } label: {
                            Image(systemName: viewModel.hasActiveFilters ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                                .foregroundColor(viewModel.hasActiveFilters ? DesignTokens.Colors.accent : DesignTokens.Colors.textSecondary)
                        }
                    }
                    .padding(.horizontal, DesignTokens.Spacing.lg)
                    .padding(.vertical, DesignTokens.Spacing.sm)
                    .background(DesignTokens.Colors.cardBackground)
                    .clipShape(Capsule())
                }
            }
            .sheet(isPresented: $viewModel.showFilters) {
                FilterSheet(viewModel: viewModel)
            }
            .navigationDestination(item: $viewModel.selectedTask) { task in
                TaskDetailView(taskId: task.id)
            }
            .navigationDestination(item: $taskIdForNav) { wrapper in
                TaskDetailView(taskId: wrapper.id)
            }
            .navigationDestination(item: $yourTasksCarouselToOpen) { ctx in
                TaskCarouselView(
                    tasks: ctx.tasks,
                    selectedTaskId: ctx.selectedTaskId,
                    onDismiss: { yourTasksCarouselToOpen = nil }
                )
            }
            .onChange(of: taskIdToOpen) { _, newValue in
                if let id = newValue {
                    taskIdForNav = TaskIdWrapper(id: id)
                    taskIdToOpen = nil
                }
            }
            .refreshable {
                await refreshFeed()
            }
            .task {
                // Rule: No mock/sample data in dev or prod — only real API data.
                await refreshFeed()
            }
        }
    }

    // MARK: - Task List
    // Feed cards are scan-only: no Accept/Offer sliders. Tap opens full-screen Task Viewer.
    // All commitment actions (Accept, Offer) happen inside TaskDetailView.

    private var taskList: some View {
        LazyVStack(spacing: DesignTokens.Spacing.md) {
            ForEach(viewModel.tasks) { task in
                TaskCardView(
                    task: task,
                    mode: .feed,
                    hasPendingOffer: viewModel.pendingOfferTaskIds.contains(task.id),
                    onTap: {
                        viewModel.selectedTask = task
                    }
                )
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.lg)
        .padding(.top, DesignTokens.Spacing.sm)
        .padding(.bottom, DesignTokens.Spacing.xxl)
    }

    private var emptyState: some View {
        VStack(spacing: DesignTokens.Spacing.lg) {
            Spacer()
            Image(systemName: "tray")
                .font(.system(size: 48))
                .foregroundColor(DesignTokens.Colors.muted)
            Text("No tasks available")
                .font(DesignTokens.Typography.title3)
                .fontWeight(.medium)
                .foregroundColor(DesignTokens.Colors.textSecondary)
            Text("Be the first to post a task.")
                .font(DesignTokens.Typography.subheadline)
                .foregroundColor(DesignTokens.Colors.textTertiary)
            Spacer()
        }
    }

    private var loadingState: some View {
        VStack {
            Spacer()
            ProgressView()
                .scaleEffect(1.2)
            Spacer()
        }
    }

    private func refreshFeed() async {
        guard let token = appState.accessToken else { return }
        let userId = appState.authUserId
        await viewModel.loadFeed(accessToken: token, excludeCreatorId: userId, providerId: userId)
        if let uid = userId {
            await yourTasksVM.loadYourTasks(userId: uid, accessToken: token)
        }
    }

}

// MARK: - ScrollOffsetKey

private struct ScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat?
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) {
        value = nextValue() ?? value
    }
}

#Preview {
    HomeFeedView(
        yourTasksVM: YourTasksViewModel(),
        taskIdToOpen: .constant(nil),
        yourTasksCarouselToOpen: .constant(nil),
        showFloatingYourTasks: .constant(false),
        selectedTab: .home,
        showYourTasksPill: false
    )
    .environment(AppState())
}
