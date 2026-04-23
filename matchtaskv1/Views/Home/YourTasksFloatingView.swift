import SwiftUI

// MARK: - YourTasksFloatingView
// Floating "Your Tasks" section. Expanded: stacked cards (mockup style), no carousel.
// Front = soonest deadline. Tap any card → full-screen task viewer.
// Rule: DesignTokens.

struct YourTasksFloatingView: View {
    @Bindable var viewModel: YourTasksViewModel
    let currentUserId: UUID
    /// task: tapped task, tasks: full list for carousel swipe
    let onTaskTap: (TaskItem, [TaskItem]) -> Void

    /// Tasks sorted by deadline (soonest first) — front-most card
    private var sortedTasks: [TaskItem] {
        viewModel.tasks.sorted { $0.completeByDeadline < $1.completeByDeadline }
    }

    var body: some View {
        VStack(spacing: 0) {
            expandedStack
        }
    }

    // MARK: - Expanded Stack (stacked cards, mockup style)

    private var expandedStack: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header with collapse
            HStack {
                Text("Your Tasks")
                    .font(DesignTokens.Typography.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(DesignTokens.Colors.textPrimary)
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.35)) {
                        viewModel.isCollapsed = true
                    }
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.caption)
                        .foregroundColor(DesignTokens.Colors.muted)
                }
            }
            .padding(.horizontal, DesignTokens.Spacing.lg)
            .padding(.bottom, DesignTokens.Spacing.sm)

            // Stacked cards — tap any to open full-screen task
            stackedCardsView
        }
        .padding(DesignTokens.Spacing.lg)
        .background(DesignTokens.Colors.background)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.xl))
        .shadow(color: DesignTokens.Shadow.elevated().color, radius: DesignTokens.Shadow.elevated().radius, x: 0, y: 4)
        .padding(.horizontal, DesignTokens.Spacing.md)
    }

    // MARK: - Stacked Cards (3 max visible, overlapping)
    // 2 cards: front 90%, 2nd shows 10%. 3+ cards: front 80%, 2nd and 3rd each 10%.

    private var stackedCardsView: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let cardCount = stackedCardItems.count
            let (cardWidth, overlap): (CGFloat, CGFloat) = if cardCount == 2 {
                (w * 0.9, w * 0.8)
            } else {
                (w * 0.8, w * 0.7)
            }
            let cardHeight: CGFloat = 130

            ZStack(alignment: .leading) {
                ForEach(Array(stackedCardItems.enumerated()), id: \.element.id) { index, item in
                    stackedCard(
                        item: item,
                        index: index,
                        cardWidth: cardWidth,
                        cardHeight: cardHeight,
                        offset: CGFloat(index) * (cardWidth - overlap),
                        zIndex: 10 - index
                    )
                }
            }
            .frame(height: cardHeight)
        }
        .frame(height: 130)
    }

    /// Up to 3 items: task, task, taskOrOverflow
    private var stackedCardItems: [StackedCardItem] {
        let tasks = sortedTasks
        if tasks.isEmpty { return [] }
        if tasks.count == 1 {
            return [.task(tasks[0])]
        }
        if tasks.count == 2 {
            return [.task(tasks[0]), .task(tasks[1])]
        }
        // 3+ tasks: card 1, card 2, card 3 (overflow or task)
        let overflowCount = tasks.count - 2
        return [
            .task(tasks[0]),
            .task(tasks[1]),
            overflowCount > 1 ? .overflow(overflowCount) : .task(tasks[2])
        ]
    }

    private enum StackedCardItem: Identifiable {
        case task(TaskItem)
        case overflow(Int)

        var id: String {
            switch self {
            case .task(let t): return t.id.uuidString
            case .overflow(let n): return "overflow-\(n)"
            }
        }
    }

    @ViewBuilder
    private func stackedCard(
        item: StackedCardItem,
        index: Int,
        cardWidth: CGFloat,
        cardHeight: CGFloat,
        offset: CGFloat,
        zIndex: Int
    ) -> some View {
        Button {
            if case .task(let task) = item {
                onTaskTap(task, sortedTasks)
            }
        } label: {
            Group {
                switch item {
                case .task(let task):
                    if index == 0 {
                        TaskCardView(
                            task: task,
                            mode: .yourTasks,
                            role: viewModel.contextualLabel(for: task, userId: currentUserId, hasPendingOffer: viewModel.offeredTaskIds.contains(task.id)),
                            hasPendingOffer: viewModel.offeredTaskIds.contains(task.id),
                            hideLocation: true,
                            fillFrame: true,
                            onTap: { onTaskTap(task, sortedTasks) }
                        )
                    } else {
                        blankCard()
                    }

                case .overflow(let count):
                    overflowCardLabel(count: count, cardWidth: cardWidth)
                }
            }
        }
        .buttonStyle(.plain)
        .frame(width: cardWidth, height: cardHeight)
        .background(
            RoundedRectangle(cornerRadius: DesignTokens.Radius.card)
                .fill(DesignTokens.Colors.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DesignTokens.Radius.card)
                .strokeBorder(DesignTokens.Colors.muted, lineWidth: 1.5)
        )
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.card))
        .offset(x: offset)
        .zIndex(Double(zIndex))
    }

    private func blankCard() -> some View {
        RoundedRectangle(cornerRadius: DesignTokens.Radius.card)
            .fill(DesignTokens.Colors.cardBackground)
            .shadow(color: DesignTokens.Shadow.card().color, radius: 6, x: 0, y: 2)
    }

    private func overflowCardLabel(count: Int, cardWidth: CGFloat) -> some View {
        ZStack(alignment: .trailing) {
            RoundedRectangle(cornerRadius: DesignTokens.Radius.card)
                .fill(DesignTokens.Colors.cardBackground)
                .shadow(color: DesignTokens.Shadow.card().color, radius: 6, x: 0, y: 2)

            Group {
                if count >= 10 {
                    VStack(spacing: 0) {
                        Text("+")
                            .font(DesignTokens.Typography.caption)
                            .fontWeight(.bold)
                        Text("\(count)")
                            .font(DesignTokens.Typography.caption)
                            .fontWeight(.bold)
                    }
                } else {
                    Text("+\(count)")
                        .font(DesignTokens.Typography.subheadline)
                        .fontWeight(.bold)
                }
            }
            .foregroundColor(DesignTokens.Colors.textSecondary)
            .padding(.trailing, cardWidth * 0.02)
        }
    }
}

// MARK: - Array Safe Subscript

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

