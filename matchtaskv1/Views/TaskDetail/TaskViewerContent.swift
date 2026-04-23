import SwiftUI
import MapKit

// MARK: - TaskViewerContent
// Single source of truth for rendering a task. Used by both full-screen and 80% carousel.
// Handles all UI states (Open/Accepted/Pending/Disputed/Released) and role-based actions.
// Rule: Same design + state logic in both presentation contexts.

struct TaskViewerContent: View {
    @Bindable var viewModel: TaskDetailViewModel
    let userRole: TaskRole?
    let viewerContext: ViewerContext
    let onClose: () -> Void
    var onOpenFullScreen: (() -> Void)? = nil
    /// Opens another user's profile (when tapping their name).
    var onOpenProfile: ((UUID, UUID?) -> Void)? = nil
    /// Opens messaging sheet directly (when tapping "Message [username]").
    /// Passes (taskId, otherUserDisplayName) for chat header.
    var onOpenMessage: ((UUID, String?) -> Void)? = nil
    /// When true (sheet carousel), header close/fullscreen are rendered by the card chrome
    var hideHeaderActions: Bool = false

    @Environment(AppState.self) private var appState

    private var isCompact: Bool { viewerContext == .sheet80Carousel }

    /// True when task is accepted, proof_submitted, or pending_confirmation — use execution layout
    private func isActiveTask(_ task: TaskItem) -> Bool {
        switch task.state {
        case .accepted, .proofSubmitted, .pendingConfirmation: return true
        default: return false
        }
    }

    var body: some View {
        bodyContent
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(isCompact ? DesignTokens.Colors.cardBackground : MTColor.background)
    }

    @ViewBuilder
    private var bodyContent: some View {
        if viewModel.isLoading && viewModel.task == nil {
            loadingView
        } else if let task = viewModel.task {
            contentView(task)
        } else {
            errorView
        }
    }

    // MARK: - Loading

    private var loadingView: some View {
        VStack(spacing: MTSpacing.lg) {
            Spacer()
            ProgressView()
                .scaleEffect(1.2)
            Text("Loading task...")
                .font(.subheadline)
                .foregroundColor(MTColor.textSecondary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Error

    private var errorView: some View {
        VStack(spacing: MTSpacing.lg) {
            Spacer()
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 48))
                .foregroundColor(MTColor.warning)
            Text("Task not found")
                .font(.headline)
                .foregroundColor(MTColor.textPrimary)
            if let msg = viewModel.errorMessage {
                Text(msg)
                    .font(.caption)
                    .foregroundColor(MTColor.textSecondary)
                    .multilineTextAlignment(.center)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Main Content

    @ViewBuilder
    private func contentView(_ task: TaskItem) -> some View {
        if isActiveTask(task) {
            activeTaskExecutionView(task)
        } else {
            listingView(task)
        }
    }

    // MARK: - Listing View (posted, viewer, etc.) — original layout

    private func listingView(_ task: TaskItem) -> some View {
        ScrollView {
            VStack(spacing: isCompact ? MTSpacing.md : MTSpacing.lg) {
                headerSection(task)
                coreDetailsSection(task)
                proofSection
                disputeSection()
                offersSection(task)
                actionsSection(task)
            }
            .padding(.bottom, isCompact ? MTSpacing.xxl : MTSpacing.xxxl)
        }
    }

    // MARK: - Active Task Execution View
    // Structured layout: header, stage tracker, countdown, map, sticky actions, details.

    private func activeTaskExecutionView(_ task: TaskItem) -> some View {
        ScrollView {
            VStack(spacing: isCompact ? MTSpacing.md : MTSpacing.lg) {
                // 1) Header
                activeTaskHeader(task)

                // 2) Stage Tracker
                StageTrackerView(taskState: task.state)

                // 3) Countdown Block
                ActiveTaskCountdownBlock(deadline: task.completeByDeadline)

                // 4) Map
                locationSection(task)

                // 5) Details below
                proofSection
                disputeSection()

                if let desc = task.description, !desc.isEmpty {
                    VStack(alignment: .leading, spacing: MTSpacing.sm) {
                        Text("Description")
                            .font(DesignTokens.Typography.caption)
                            .foregroundColor(DesignTokens.Colors.textSecondary)
                        Text(desc)
                            .font(.body)
                            .foregroundColor(DesignTokens.Colors.textPrimary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                activeTaskMetadataSection(task)
                messageOtherUserSection(task)
            }
            .padding(.horizontal, MTSpacing.lg)
            .padding(.bottom, isCompact ? MTSpacing.xxl : MTSpacing.xxxl)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Action area — always visible above tab bar (tab bar overlays bottom ~80pt)
            activeTaskActionArea(task)
                .padding(.bottom, 80)
        }
    }

    private func activeTaskHeader(_ task: TaskItem) -> some View {
        let isNonCreator = appState.authUserId.map { !viewModel.isCreator(userId: $0) } ?? false
        let showCreatorAboveTag = isNonCreator && (task.creatorDisplayName != nil && !(task.creatorDisplayName ?? "").isEmpty)
        return VStack(alignment: .leading, spacing: MTSpacing.sm) {
            HStack(alignment: .top) {
                // Left: title, creator name (non-creators only)
                VStack(alignment: .leading, spacing: MTSpacing.xs) {
                    Text(task.title)
                        .font(isCompact ? .title3 : .title2)
                        .fontWeight(.bold)
                        .foregroundColor(DesignTokens.Colors.textPrimary)

                    // Creator name right under title (providers/viewers only)
                    if showCreatorAboveTag {
                        if let openProfile = onOpenProfile {
                            TappableUsernameView(
                                displayName: task.creatorDisplayName ?? "Creator",
                                userId: task.creatorId,
                                taskId: task.id,
                                onTap: openProfile
                            )
                        } else {
                            Text(task.creatorDisplayName ?? "Creator")
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(DesignTokens.Colors.textPrimary)
                        }
                    }
                }

                Spacer()

                // Right: price (same level as title), contextual badge below
                VStack(alignment: .trailing, spacing: MTSpacing.xs) {
                    TaskPayoutView(
                        task: task,
                        font: isCompact ? .title3 : .title,
                        fontWeight: .bold
                    )
                    Text(contextualHeaderLabel(task: task, userRole: userRole, creatorNameAbove: showCreatorAboveTag))
                        .font(DesignTokens.Typography.caption)
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                        .padding(.horizontal, DesignTokens.Spacing.sm)
                        .padding(.vertical, DesignTokens.Spacing.xxs)
                        .background(DesignTokens.Colors.muted.opacity(0.2))
                        .clipShape(Capsule())
                }

                if !hideHeaderActions {
                    Button(action: onClose) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundColor(DesignTokens.Colors.textTertiary)
                    }
                }
            }
        }
        .padding(.top, isCompact ? MTSpacing.sm : MTSpacing.md)
    }

    private func activeTaskMetadataSection(_ task: TaskItem) -> some View {
        // Details box: Category, Location, Proof only. Creator row removed for non-creators;
        // creator name is shown above the contextual tag (e.g. "You accepted") in the header.
        VStack(spacing: MTSpacing.sm) {
            metadataRow(icon: "tag", label: "Category", value: task.category.displayLabel)
            metadataRow(icon: task.locationType == .physical ? "mappin" : "wifi", label: "Location", value: task.distanceDisplay)
            metadataRow(icon: "checkmark.shield", label: "Proof", value: task.proofRequirement.displayLabel)
        }
        .padding(MTSpacing.lg)
        .mtCard()
    }

    @ViewBuilder
    private func activeTaskActionArea(_ task: TaskItem) -> some View {
        if let userId = appState.authUserId,
           viewModel.isProvider(userId: userId) || viewModel.isCreator(userId: userId) {
            VStack(spacing: MTSpacing.md) {
                if viewModel.isProvider(userId: userId) {
                    providerStickyActions(task)
                } else {
                    creatorStickyActions(task)
                }
            }
            .padding(MTSpacing.lg)
            .frame(maxWidth: .infinity)
            .background(DesignTokens.Colors.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
        }
    }

    @ViewBuilder
    private func providerStickyActions(_ task: TaskItem) -> some View {
        if task.state == .accepted {
            Button { viewModel.showProofSubmission = true } label: {
                Text("Submit Proof")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(DesignTokens.Colors.success)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
            }
            Button { viewModel.showCancelConfirmation = true } label: {
                Text("Cancel")
                    .font(.subheadline)
                    .foregroundColor(DesignTokens.Colors.error)
            }
        }

        if task.state == .proofSubmitted || task.state == .pendingConfirmation {
            Text("Pending Confirmation")
                .font(DesignTokens.Typography.headline)
                .foregroundColor(DesignTokens.Colors.warning)
                .frame(maxWidth: .infinity)
                .padding()
                .background(DesignTokens.Colors.warningSubtle)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
        }
    }

    @ViewBuilder
    private func creatorStickyActions(_ task: TaskItem) -> some View {
        if task.state == .accepted {
            let slot = viewModel.slots.first
            let providerName = slot?.providerDisplayName ?? "provider"
            if let slot = slot, let openProfile = onOpenProfile {
                HStack(spacing: MTSpacing.xs) {
                    Text("Waiting for")
                        .fontWeight(.medium)
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                    TappableUsernameView(
                        displayName: providerName,
                        userId: slot.providerId,
                        taskId: task.id,
                        onTap: openProfile
                    )
                }
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(DesignTokens.Colors.muted.opacity(0.3))
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
            } else {
                Text("Waiting for \(providerName)")
                    .fontWeight(.medium)
                    .foregroundColor(DesignTokens.Colors.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(DesignTokens.Colors.muted.opacity(0.3))
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
            }

            Button { viewModel.showCancelConfirmation = true } label: {
                Text("Cancel")
                    .font(.subheadline)
                    .foregroundColor(DesignTokens.Colors.error)
            }
        }

        if task.state == .pendingConfirmation {
            Button { viewModel.showConfirmCompletion = true } label: {
                Text("Confirm Completion")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(DesignTokens.Colors.success)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
            }

            Button { viewModel.showDisputeSheet = true } label: {
                Text("Open Dispute")
                    .fontWeight(.medium)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .foregroundColor(DesignTokens.Colors.warning)
                    .overlay(RoundedRectangle(cornerRadius: DesignTokens.Radius.md).stroke(DesignTokens.Colors.warning, lineWidth: 1.5))
            }
        }
    }

    // MARK: - A) Header (always)

    private func headerSection(_ task: TaskItem) -> some View {
        VStack(alignment: .leading, spacing: isCompact ? MTSpacing.xs : MTSpacing.sm) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: MTSpacing.xs) {
                    Text(task.title)
                        .font(isCompact ? .title3 : .title2)
                        .fontWeight(.bold)
                        .foregroundColor(MTColor.textPrimary)

                    HStack(spacing: MTSpacing.md) {
                        TaskPayoutView(
                            task: task,
                            font: isCompact ? .title3 : .title,
                            fontWeight: .bold
                        )

                        Text(contextualHeaderLabel(task: task, userRole: userRole))
                            .font(DesignTokens.Typography.caption)
                            .foregroundColor(DesignTokens.Colors.textSecondary)
                            .padding(.horizontal, DesignTokens.Spacing.sm)
                            .padding(.vertical, DesignTokens.Spacing.xxs)
                            .background(DesignTokens.Colors.muted.opacity(0.2))
                            .clipShape(Capsule())
                    }

                    StatusChipView(state: task.state)
                }

                Spacer()

                if !hideHeaderActions {
                    HStack(spacing: MTSpacing.sm) {
                        if isCompact, let openFull = onOpenFullScreen {
                            Button(action: openFull) {
                                Text("Full screen")
                                    .font(.caption)
                                    .foregroundColor(MTColor.primary)
                            }
                        }
                        Button(action: onClose) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title2)
                                .foregroundColor(MTColor.textTertiary)
                        }
                    }
                }
            }

            CountdownTimer(deadline: task.completeByDeadline)
        }
        .padding(.horizontal, MTSpacing.lg)
        .padding(.top, isCompact ? MTSpacing.sm : MTSpacing.md)
    }

    // MARK: - B) Core Details (always)

    private func coreDetailsSection(_ task: TaskItem) -> some View {
        VStack(alignment: .leading, spacing: MTSpacing.md) {
            if let desc = task.description, !desc.isEmpty {
                Text(desc)
                    .font(.body)
                    .foregroundColor(MTColor.textPrimary)
            }

            locationSection(task)
            metadataSection(task)
        }
        .padding(.horizontal, MTSpacing.lg)
    }

    private func locationSection(_ task: TaskItem) -> some View {
        Group {
            if task.locationType == .physical, let coord = task.coordinate {
                Map {
                    Annotation("", coordinate: coord) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.title2)
                            .foregroundColor(MTColor.primary)
                    }
                    MapCircle(center: coord, radius: task.radiusMeters ?? 400)
                        .foregroundStyle(MTColor.primary.opacity(0.1))
                        .stroke(MTColor.primary, lineWidth: 1)
                }
                .frame(height: isCompact ? 140 : 180)
                .clipShape(RoundedRectangle(cornerRadius: MTRadius.card))
            } else {
                HStack {
                    Image(systemName: "wifi")
                        .foregroundColor(MTColor.textTertiary)
                    Text("Remote")
                        .font(.subheadline)
                        .foregroundColor(MTColor.textPrimary)
                }
            }
        }
    }

    private func metadataSection(_ task: TaskItem) -> some View {
        VStack(spacing: MTSpacing.sm) {
            metadataRow(icon: "tag", label: "Category", value: task.category.displayLabel)
            metadataRow(icon: task.locationType == .physical ? "mappin" : "wifi", label: "Location", value: task.distanceDisplay)
            metadataRow(icon: "checkmark.shield", label: "Proof", value: task.proofRequirement.displayLabel)
            if task.isMultiSlot {
                metadataRow(icon: "person.2", label: "Slots", value: "\(task.remainingSlots) of \(task.totalSlots) remaining")
            }
            if let rep = task.creatorReputation {
                let postedBy = task.creatorDisplayName.map { "Posted by \($0)" } ?? "Reputation"
                metadataRow(icon: "star.fill", label: postedBy, value: "\(Int(rep))/100")
            }
        }
        .padding(MTSpacing.lg)
        .mtCard()
        .padding(.horizontal, MTSpacing.lg)
    }

    private func metadataRow(icon: String, label: String, value: String) -> some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(MTColor.textTertiary)
                .frame(width: 24)
            Text(label)
                .font(.subheadline)
                .foregroundColor(MTColor.textSecondary)
            Spacer()
            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(MTColor.textPrimary)
        }
    }

    // MARK: - Proof Section

    @ViewBuilder
    private var proofSection: some View {
        if viewModel.proofRecord != nil {
            VStack(spacing: MTSpacing.sm) {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(MTColor.success)
                    Text("Proof Submitted")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    Spacer()
                    if let slot = viewModel.mySlot, slot.isInDisputeWindow {
                        Text("Dispute available for \(slot.disputeWindowEndsAt?.timeRemainingString() ?? "")")
                            .font(.caption)
                            .foregroundColor(MTColor.warning)
                    }
                }
            }
            .padding(MTSpacing.lg)
            .background(MTColor.success.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: MTRadius.card))
            .padding(.horizontal, MTSpacing.lg)
        }
    }

    // MARK: - Dispute Section

    @ViewBuilder
    private func disputeSection() -> some View {
        if let dispute = viewModel.dispute {
            VStack(alignment: .leading, spacing: MTSpacing.sm) {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(MTColor.warning)
                    Text("Dispute: \(dispute.status.displayLabel)")
                        .font(.subheadline)
                        .fontWeight(.medium)
                }
                Text(dispute.reason)
                    .font(.caption)
                    .foregroundColor(MTColor.textSecondary)
                if let resolution = dispute.resolution {
                    Text("Resolution: \(resolution.displayLabel)")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(MTColor.primary)
                }
            }
            .padding(MTSpacing.lg)
            .background(MTColor.warning.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: MTRadius.card))
            .padding(.horizontal, MTSpacing.lg)
        }
    }

    // MARK: - Offers Section

    @ViewBuilder
    private func offersSection(_ task: TaskItem) -> some View {
        if let userId = appState.authUserId,
           viewModel.isCreator(userId: userId),
           !viewModel.offers.isEmpty,
           let token = appState.accessToken {
            OfferListView(
                offers: viewModel.offers,
                task: task,
                onAcceptOffer: { offer in await viewModel.acceptOffer(offer, accessToken: token) },
                onDeclineOffer: { offer in await viewModel.declineOffer(offer, accessToken: token) }
            )
        }
    }

    // MARK: - C) Actions (role + state)

    @ViewBuilder
    private func actionsSection(_ task: TaskItem) -> some View {
        if let userId = appState.authUserId {
            VStack(spacing: MTSpacing.md) {
                if !viewModel.isCreator(userId: userId) && !viewModel.isProvider(userId: userId) && task.state == .posted {
                    AcceptTaskSlidersView(
                        task: task,
                        hasPendingOffer: viewModel.hasPendingOfferFromUser(userId: userId),
                        onAccept: {
                            Task { await viewModel.acceptTask(providerId: userId, accessToken: appState.accessToken ?? "") }
                        },
                        onOffer: task.offersEnabled ? { amount in
                            Task { await viewModel.submitOffer(amount: amount, providerId: userId, accessToken: appState.accessToken ?? "") }
                        } : nil
                    )
                }

                if viewModel.isProvider(userId: userId) {
                    providerActions(task)
                }

                if viewModel.isCreator(userId: userId) {
                    creatorActions(task)
                }
            }
            .padding(.horizontal, MTSpacing.lg)
        }
    }

    @ViewBuilder
    private func providerActions(_ task: TaskItem) -> some View {
        if task.state == .accepted {
            Button { viewModel.showProofSubmission = true } label: {
                Text("Submit Proof")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(MTColor.primary)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: MTRadius.md))
            }

            Button { viewModel.showCancelConfirmation = true } label: {
                Text("Cancel")
                    .font(.subheadline)
                    .foregroundColor(MTColor.error)
            }
        }

        if task.state == .proofSubmitted || task.state == .pendingConfirmation {
            Text("Pending Confirmation")
                .font(.headline)
                .foregroundColor(MTColor.warning)
                .frame(maxWidth: .infinity)
                .padding()
                .background(MTColor.warning.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: MTRadius.md))
        }
    }

    @ViewBuilder
    private func creatorActions(_ task: TaskItem) -> some View {
        if task.state == .posted {
            Button { viewModel.showCancelConfirmation = true } label: {
                Text("Cancel Task")
                    .font(.subheadline)
                    .foregroundColor(MTColor.error)
            }
        }

        if task.state == .pendingConfirmation {
            Button { viewModel.showConfirmCompletion = true } label: {
                Text("Confirm Completion")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(MTColor.success)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: MTRadius.md))
            }

            Button {
                viewModel.showDisputeSheet = true
            } label: {
                Text("Open Dispute")
                    .fontWeight(.medium)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .foregroundColor(MTColor.warning)
                    .overlay(RoundedRectangle(cornerRadius: MTRadius.md).stroke(MTColor.warning, lineWidth: 1.5))
            }
        }
    }

    // MARK: - Message Other User Section
    // Shows "Message [username]" — tap opens messaging sheet directly (not profile).

    @ViewBuilder
    private func messageOtherUserSection(_ task: TaskItem) -> some View {
        if task.state == .accepted || task.state == .proofSubmitted || task.state == .pendingConfirmation,
           let userId = appState.authUserId,
           (viewModel.isCreator(userId: userId) || viewModel.isProvider(userId: userId)),
           let openMessage = onOpenMessage {
            let otherDisplayName: String = if viewModel.isCreator(userId: userId),
                let slot = viewModel.slots.first {
                slot.providerDisplayName ?? "Provider"
            } else {
                task.creatorDisplayName ?? "Creator"
            }
            Button {
                openMessage(task.id, otherDisplayName)
            } label: {
                HStack(spacing: MTSpacing.sm) {
                    Image(systemName: "message")
                        .foregroundColor(DesignTokens.Colors.accent)
                    Text("Message \(otherDisplayName)")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(DesignTokens.Colors.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundColor(DesignTokens.Colors.textTertiary)
                }
                .padding(MTSpacing.lg)
                .background(DesignTokens.Colors.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Contextual Header Label
// Returns natural phrasing based on role — no static "Creator" or "Provider" tags.
// When creatorNameAbove is true (non-creators), viewer tag is "Posted" to avoid duplicating the name.

private func contextualHeaderLabel(task: TaskItem, userRole: TaskRole?, creatorNameAbove: Bool = false) -> String {
    guard let role = userRole else { return "Viewing" }
    switch role {
    case .creator:
        return RoleContextualizer.creatorContextualLabel(task: task, state: task.state)
    case .provider:
        return RoleContextualizer.providerContextualLabel(task: task, state: task.state)
    case .viewer:
        if creatorNameAbove {
            return "Posted"
        }
        return RoleContextualizer.viewerContextualLabel(task: task, creatorDisplayName: task.creatorDisplayName)
    }
}
