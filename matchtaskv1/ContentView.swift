import SwiftUI

// MARK: - ContentView
// Root view: gates between auth flow and main tab container.
// Authenticated users see 5-tab layout with custom tab bar; others see login.
// Rule: Modular, no default Apple styling.

struct ContentView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        Group {
            if appState.isAuthenticated {
                MainTabView()
            } else {
                LoginView()
            }
        }
        .animation(.easeInOut(duration: 0.3), value: appState.isAuthenticated)
    }
}

// MARK: - MainTabView
// 5 tabs: Home, Activity, Post (center), Notifications, Profile.
// Your Tasks: floating on all tabs except Post and Activity(Active). No reserved top space.
// Pill: left on Home, right on Activity/Notifications/Profile.

struct MainTabView: View {
    @State private var selectedTab: AppTab = .home
    @State private var showPostTask = false
    @State private var yourTasksVM = YourTasksViewModel()
    @State private var taskIdToOpenFromOverlay: UUID?
    @State private var yourTasksCarouselToOpen: YourTasksCarouselContext?
    @State private var showFloatingYourTasks = false
    @State private var activitySegment: ActivitySegment = .active
    @Environment(AppState.self) private var appState

    /// Your Tasks shown on all tabs except Post and Activity(Active). No reserved space.
    private var shouldShowYourTasks: Bool {
        guard !yourTasksVM.tasks.isEmpty else { return false }
        guard selectedTab != .post else { return false }
        if selectedTab == .activity, activitySegment == .active { return false }
        return true
    }

    var body: some View {
        ZStack(alignment: .top) {
            // Tab content — no reserved top space
            Group {
                switch selectedTab {
                case .home, .post:
                    HomeFeedView(
                        yourTasksVM: yourTasksVM,
                        taskIdToOpen: $taskIdToOpenFromOverlay,
                        yourTasksCarouselToOpen: $yourTasksCarouselToOpen,
                        showFloatingYourTasks: $showFloatingYourTasks,
                        selectedTab: selectedTab,
                        showYourTasksPill: selectedTab != .post && shouldShowYourTasks && showFloatingYourTasks && yourTasksVM.isCollapsed
                    )
                case .activity:
                    ActivityView(
                        yourTasksVM: yourTasksVM,
                        activitySegment: $activitySegment,
                        showYourTasksPill: shouldShowYourTasks && yourTasksVM.isCollapsed,
                        onTaskTap: { task in
                            taskIdToOpenFromOverlay = task.id
                            selectedTab = .home
                        }
                    )
                case .notifications:
                    NotificationsView(
                        yourTasksVM: yourTasksVM,
                        showYourTasksPill: shouldShowYourTasks && yourTasksVM.isCollapsed,
                        onTaskTap: { task in
                            taskIdToOpenFromOverlay = task.id
                            selectedTab = .home
                        }
                    )
                case .profile:
                    ProfileView(
                        yourTasksVM: yourTasksVM,
                        showYourTasksPill: shouldShowYourTasks && yourTasksVM.isCollapsed,
                        onTaskTap: { task in
                            taskIdToOpenFromOverlay = task.id
                            selectedTab = .home
                        }
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Your Tasks floating overlay — only when expanded (collapsed = pill in toolbar).
            // On Home: only show when user has scrolled (showFloatingYourTasks), else inline section is visible.
            if shouldShowYourTasks && !yourTasksVM.isCollapsed && (selectedTab != .home || showFloatingYourTasks) {
                VStack {
                    YourTasksFloatingView(
                        viewModel: yourTasksVM,
                        currentUserId: appState.authUserId ?? UUID(),
                        onTaskTap: { task, tasks in
                            yourTasksCarouselToOpen = YourTasksCarouselContext(tasks: tasks, selectedTaskId: task.id)
                            taskIdToOpenFromOverlay = nil
                            selectedTab = .home
                            withAnimation(.easeInOut(duration: 0.35)) {
                                yourTasksVM.isCollapsed = true
                            }
                        }
                    )
                    Spacer()
                }
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .move(edge: .top)),
                    removal: .opacity.combined(with: .move(edge: .top))
                ))
            }
        }
        .animation(.easeInOut(duration: 0.35), value: yourTasksVM.isCollapsed)
        .animation(.easeInOut(duration: 0.2), value: activitySegment)
        .overlay(alignment: .bottom) {
            CustomTabBar(selectedTab: $selectedTab)
        }
        .onChange(of: selectedTab) { _, newValue in
            if newValue == .post {
                showPostTask = true
                showFloatingYourTasks = false
            }
        }
        .sheet(isPresented: $showPostTask, onDismiss: {
            if selectedTab == .post {
                selectedTab = .home
            }
            // Refresh Your Tasks when sheet closes (posted or cancelled) so new tasks appear
            Task { await loadYourTasksIfNeeded() }
        }) {
            PostTaskSheet()
        }
        .task {
            await loadYourTasksIfNeeded()
        }
    }

    private func loadYourTasksIfNeeded() async {
        guard let userId = appState.authUserId, let token = appState.accessToken else { return }
        await yourTasksVM.loadYourTasks(userId: userId, accessToken: token)
    }
}

#Preview {
    ContentView()
        .environment(AppState())
}
