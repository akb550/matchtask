import SwiftUI

// MARK: - TaskCarouselView
// Swipeable carousel for Your Tasks with page dots. Opens when tapping a task from Your Tasks.
// Rule: DesignTokens.

struct TaskCarouselView: View {
    let tasks: [TaskItem]
    let selectedTaskId: UUID
    var onDismiss: (() -> Void)? = nil
    @Environment(AppState.self) private var appState

    @State private var currentIndex: Int

    private var sortedTasks: [TaskItem] {
        tasks.sorted { $0.completeByDeadline < $1.completeByDeadline }
    }

    init(tasks: [TaskItem], selectedTaskId: UUID, onDismiss: (() -> Void)? = nil) {
        self.tasks = tasks
        self.selectedTaskId = selectedTaskId
        self.onDismiss = onDismiss
        let sorted = tasks.sorted { $0.completeByDeadline < $1.completeByDeadline }
        _currentIndex = State(initialValue: sorted.firstIndex { $0.id == selectedTaskId } ?? 0)
    }

    var body: some View {
        TabView(selection: $currentIndex) {
            ForEach(Array(sortedTasks.enumerated()), id: \.element.id) { index, task in
                TaskDetailView(taskId: task.id)
                    .tag(index)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .always))
        .indexViewStyle(.page(backgroundDisplayMode: .always))
        .onDisappear { onDismiss?() }
    }
}

// MARK: - YourTasksCarouselContext (for navigation)
// Wraps tasks + selected for carousel. Hashable for navigationDestination.

struct YourTasksCarouselContext: Identifiable, Hashable {
    var id: UUID { selectedTaskId }
    let tasks: [TaskItem]
    let selectedTaskId: UUID
}
