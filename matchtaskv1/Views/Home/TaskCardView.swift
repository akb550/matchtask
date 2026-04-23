import SwiftUI

// MARK: - TaskCardView
// Individual task card. Feed mode: scan-only, no sliders — tap opens full-screen Task Viewer.
// YourTasks mode: compact card with role, payout, timer, status.
// Rule: DesignTokens, StatusChipView, smooth press animation.
// IMPORTANT: Accept/Offer sliders live in TaskViewerContent (full-screen) only — Home feed is a scanning surface.

enum TaskCardMode {
    case feed           // Scan-only: title, payout, distance, time, status, reputation. No sliders.
    case yourTasks      // Compact: role, payout, timer, status
}

struct TaskCardView: View {
    let task: TaskItem
    let mode: TaskCardMode
    let role: String?   // Contextual label for yourTasks mode (e.g. "You posted", "You accepted")
    let hasPendingOffer: Bool
    let hideLocation: Bool
    let fillFrame: Bool
    let onAccept: (() -> Void)?
    let onOffer: ((Double) -> Void)?
    let onTap: () -> Void

    init(
        task: TaskItem,
        mode: TaskCardMode = .feed,
        role: String? = nil,
        hasPendingOffer: Bool = false,
        hideLocation: Bool = false,
        fillFrame: Bool = false,
        onAccept: (() -> Void)? = nil,
        onOffer: ((Double) -> Void)? = nil,
        onTap: @escaping () -> Void
    ) {
        self.task = task
        self.mode = mode
        self.role = role
        self.hasPendingOffer = hasPendingOffer
        self.hideLocation = hideLocation
        self.fillFrame = fillFrame
        self.onAccept = onAccept
        self.onOffer = onOffer
        self.onTap = onTap
    }

    @State private var isPressed = false

    private var isAccepted: Bool {
        task.state == .accepted || task.state == .proofSubmitted || task.state == .pendingConfirmation
    }

    var body: some View {
        Button(action: onTap) {
            Group {
                switch mode {
                case .feed:
                    feedCardContent
                case .yourTasks:
                    yourTasksCardContent
                }
            }
            .padding(mode == .feed ? DesignTokens.Spacing.md : DesignTokens.Spacing.lg)
            .frame(maxWidth: fillFrame ? .infinity : nil, maxHeight: fillFrame ? .infinity : nil, alignment: .topLeading)
            .background(cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.card))
            .shadow(color: DesignTokens.Shadow.card().color, radius: DesignTokens.Shadow.card().radius, x: 0, y: 2)
            .scaleEffect(isPressed ? 0.98 : 1.0)
            .animation(.easeInOut(duration: 0.15), value: isPressed)
        }
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in isPressed = true }
                .onEnded { _ in isPressed = false }
        )
    }

    // MARK: - Feed Card (scan-only, no sliders)
    // Lightweight, compact layout. Payout in box style. Entire card tappable → Task Viewer.

    private var feedCardContent: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            // Row 1: Title (left) + Payout (right, bold, accent, box style)
            HStack(alignment: .top) {
                Text(task.title)
                    .font(DesignTokens.Typography.headline)
                    .foregroundColor(DesignTokens.Colors.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: DesignTokens.Spacing.sm)

                payoutBox
            }

            // Row 2: Distance + Time remaining (urgent = slight color shift)
            HStack(spacing: DesignTokens.Spacing.md) {
                Label(task.distanceDisplay, systemImage: task.locationType == .physical ? "mappin.circle" : "wifi")
                    .font(DesignTokens.Typography.subheadline)
                    .foregroundColor(DesignTokens.Colors.textSecondary)

                Label(task.completeByDeadline.timeRemainingString(), systemImage: "clock")
                    .font(DesignTokens.Typography.subheadline)
                    .foregroundColor(task.completeByDeadline.isUrgent ? DesignTokens.Colors.error : DesignTokens.Colors.textSecondary)
            }

            // Row 3: Status chip + Reputation
            HStack(spacing: DesignTokens.Spacing.md) {
                StatusChipView(state: task.state, displayOverride: hasPendingOffer ? "Offered" : nil)
                if let rep = task.creatorReputation, rep > 0 {
                    Text("★ \(Int(rep))/100")
                        .font(DesignTokens.Typography.caption)
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                }
                Spacer(minLength: 0)

                // Navigation indicator: chevron
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(DesignTokens.Colors.textTertiary)
            }
        }
    }

    /// Payout amount. When accepted offer: new price (box) on top, original (strikethrough) below.
    private var payoutBox: some View {
        TaskPayoutView(
            task: task,
            font: DesignTokens.Typography.title3,
            fontWeight: .bold,
            priceColor: DesignTokens.Colors.accent,
            alwaysShowBox: true
        )
    }

    // MARK: - Your Tasks Card (compact)

    private var yourTasksCardContent: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
            // Row 1: Title + Payout
            HStack(alignment: .top) {
                Text(task.title)
                    .font(DesignTokens.Typography.headline)
                    .foregroundColor(DesignTokens.Colors.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Spacer()

                TaskPayoutView(
                    task: task,
                    font: DesignTokens.Typography.title3,
                    fontWeight: .bold,
                    priceColor: DesignTokens.Colors.accent
                )
            }

            // Row 2: Role (if any) + Location (unless hidden) + Time
            HStack(spacing: DesignTokens.Spacing.lg) {
                if let role {
                    Text(role)
                        .font(DesignTokens.Typography.caption)
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                }
                if !hideLocation {
                    Label(task.distanceDisplay, systemImage: task.locationType == .physical ? "mappin.circle" : "wifi")
                        .font(DesignTokens.Typography.subheadline)
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                }
                Label(task.completeByDeadline.timeRemainingString(), systemImage: "clock")
                    .font(DesignTokens.Typography.subheadline)
                    .foregroundColor(task.completeByDeadline.isUrgent ? DesignTokens.Colors.error : DesignTokens.Colors.textSecondary)
            }

            // Row 3: Status chip + Reputation + Slots
            HStack(spacing: DesignTokens.Spacing.lg) {
                StatusChipView(state: task.state, displayOverride: hasPendingOffer ? "Offered" : nil)
                if let rep = task.creatorReputation, rep > 0 {
                    Label("\(Int(rep))/100", systemImage: "star.fill")
                        .font(DesignTokens.Typography.caption)
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                }
                if task.isMultiSlot {
                    Label("\(task.remainingSlots)/\(task.totalSlots) slots", systemImage: "person.2")
                        .font(DesignTokens.Typography.caption)
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                }
                Spacer()
            }
        }
    }

    private var cardBackground: Color {
        if isAccepted {
            return DesignTokens.Colors.successSubtle.opacity(0.6)
        }
        return DesignTokens.Colors.cardBackground
    }
}

// Preview requires valid TaskItem — use in app or add fixture
