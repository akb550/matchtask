import SwiftUI

// MARK: - AcceptTaskSlidersView
// Two sliders: Accept (at listed price) and Accept for X (custom offer).
// Uses AcceptSlideButtonView — bold, brand-owned, Stripe+Uber feel.
// Rule: DesignTokens.

struct AcceptTaskSlidersView: View {
    let task: TaskItem
    let hasPendingOffer: Bool
    let onAccept: () -> Void
    let onOffer: ((Double) -> Void)?

    @State private var offerAmount: Int
    @State private var isAccepting = false
    @State private var isOffering = false
    @State private var showOfferEditor = false
    /// Merge animation: which slider was confirmed (nil = not merging)
    @State private var mergeType: MergeType? = nil
    /// Border starts fading when checkmark appears (earlier than merge)
    @State private var borderFadingStarted = false

    private enum MergeType {
        case accept
        case offer
    }

    init(
        task: TaskItem,
        hasPendingOffer: Bool = false,
        onAccept: @escaping () -> Void,
        onOffer: ((Double) -> Void)? = nil
    ) {
        self.task = task
        self.hasPendingOffer = hasPendingOffer
        self.onAccept = onAccept
        self.onOffer = onOffer
        let base = Int(task.providerPayout.rounded())
        let delta = max(1, base / 5)
        let range = (base - delta)...(base + delta)
        self._offerAmount = State(initialValue: range.randomElement() ?? base)
    }

    private var isAccepted: Bool {
        task.state == .accepted || task.state == .proofSubmitted || task.state == .pendingConfirmation
    }

    private var showSliders: Bool {
        !isAccepted && !hasPendingOffer
    }

    var body: some View {
        VStack(spacing: DesignTokens.Spacing.sm) {
            if showSliders {
                ZStack {
                    // Sliders — fade out during merge
                    VStack(spacing: DesignTokens.Spacing.sm) {
                        AcceptSlideButtonView(
                            title: "Accept",
                            amount: nil,
                            isPrimary: true,
                            state: isOffering ? .disabled : .default,
                            onConfirm: { startMergeAndAccept() },
                            showCompletedFromParent: mergeType == .accept,
                            onCompletedStateReached: { borderFadingStarted = true }
                        )

                        if task.offersEnabled, onOffer != nil {
                            AcceptSlideButtonView(
                                title: "Accept for",
                                amount: "$\(offerAmount)",
                                isPrimary: false,
                                state: isAccepting ? .disabled : .default,
                                onConfirm: { startMergeAndOffer() },
                                onAmountIncrement: { offerAmount += 1 },
                                onAmountDecrement: { offerAmount = max(1, offerAmount - 1) },
                                onAmountTap: { showOfferEditor = true },
                                showCompletedFromParent: mergeType == .offer,
                                onCompletedStateReached: { borderFadingStarted = true }
                            )
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .opacity(mergeType != nil ? 0 : 1)

                    // Merged pill — fades in during merge
                    if mergeType != nil {
                        mergedPill
                            .transition(.opacity.combined(with: .scale(scale: 0.95)))
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(DesignTokens.Spacing.md)
                .padding(.bottom, DesignTokens.Spacing.sm)
                .overlay(
                    RoundedRectangle(cornerRadius: DesignTokens.Radius.card)
                        .strokeBorder(DesignTokens.Colors.primary, lineWidth: 2.5)
                        .opacity((mergeType == nil && !borderFadingStarted) ? 1 : 0)
                        .animation(.easeOut(duration: 0.5), value: mergeType)
                        .animation(.easeOut(duration: 0.5), value: borderFadingStarted)
                )
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.card))
            } else {
                statusPill
            }
        }
        .sheet(isPresented: $showOfferEditor) {
            offerAmountSheet
        }
        .onChange(of: isAccepted) { _, accepted in
            if accepted { mergeType = nil; borderFadingStarted = false }
        }
        .onChange(of: hasPendingOffer) { _, offered in
            if offered { mergeType = nil; borderFadingStarted = false }
        }
    }

    // MARK: - Offer Amount Sheet

    private var offerAmountSheet: some View {
        NavigationStack {
            VStack(spacing: DesignTokens.Spacing.lg) {
                Text("Enter your offer amount")
                    .font(DesignTokens.Typography.headline)
                    .foregroundColor(DesignTokens.Colors.textPrimary)

                HStack {
                    Text("$")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                    TextField("Amount", value: $offerAmount, format: .number)
                        .font(.title2)
                        .fontWeight(.bold)
                        .keyboardType(.numberPad)
                }
                .padding(DesignTokens.Spacing.md)
                .background(DesignTokens.Colors.background)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))

                Spacer()
            }
            .padding(DesignTokens.Spacing.xl)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        offerAmount = max(1, offerAmount)
                        showOfferEditor = false
                    }
                }
            }
        }
    }

    // MARK: - Merged Pill
    // Single pill showing "Accepted" or "Offered" with checkmark (per design reference)

    private var mergedPill: some View {
        let pillHeight: CGFloat = 76
        let isOffer = mergeType == .offer
        return HStack(spacing: DesignTokens.Spacing.md) {
            Spacer(minLength: 0)
            Text(isOffer ? "Offered" : "Accepted")
                .font(.system(size: pillHeight * 0.4, weight: .bold))
                .foregroundColor(DesignTokens.Colors.textPrimary)
            Spacer(minLength: 0)
            ZStack {
                Circle()
                    .fill(isOffer ? DesignTokens.Colors.warning : DesignTokens.Colors.success)
                    .overlay(Circle().strokeBorder(DesignTokens.Colors.primary, lineWidth: 2))
                    .frame(width: 56, height: 56)
                Image(systemName: "checkmark")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.white)
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.lg)
        .frame(height: pillHeight)
        .background(isOffer ? DesignTokens.Colors.warningSubtle : DesignTokens.Colors.successSubtle)
        .clipShape(RoundedRectangle(cornerRadius: pillHeight / 2))
        .overlay(
            RoundedRectangle(cornerRadius: pillHeight / 2)
                .strokeBorder(isOffer ? DesignTokens.Colors.warning : DesignTokens.Colors.success, lineWidth: 2.5)
        )
    }

    // MARK: - Status Pill
    // Full pill with checkmark — stays in task card as marker (same style as merged pill)

    private var statusPill: some View {
        let pillHeight: CGFloat = 76
        let isOffer = hasPendingOffer
        return HStack(spacing: DesignTokens.Spacing.md) {
            Spacer(minLength: 0)
            Text(isOffer ? "Offered" : "Accepted")
                .font(.system(size: pillHeight * 0.4, weight: .bold))
                .foregroundColor(DesignTokens.Colors.textPrimary)
            Spacer(minLength: 0)
            ZStack {
                Circle()
                    .fill(isOffer ? DesignTokens.Colors.warning : DesignTokens.Colors.success)
                    .overlay(Circle().strokeBorder(DesignTokens.Colors.primary, lineWidth: 2))
                    .frame(width: 56, height: 56)
                Image(systemName: "checkmark")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.white)
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.lg)
        .frame(height: pillHeight)
        .background(isOffer ? DesignTokens.Colors.warningSubtle : DesignTokens.Colors.successSubtle)
        .clipShape(RoundedRectangle(cornerRadius: pillHeight / 2))
        .overlay(
            RoundedRectangle(cornerRadius: pillHeight / 2)
                .strokeBorder(isOffer ? DesignTokens.Colors.warning : DesignTokens.Colors.success, lineWidth: 2.5)
        )
    }

    // MARK: - Actions

    private func startMergeAndAccept() {
        guard !isAccepting else { return }
        isAccepting = true
        withAnimation(.easeOut(duration: 0.5)) {
            mergeType = .accept
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            onAccept()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            isAccepting = false
        }
    }

    private func startMergeAndOffer() {
        guard !isOffering, let onOffer else { return }
        isOffering = true
        withAnimation(.easeOut(duration: 0.5)) {
            mergeType = .offer
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            onOffer(Double(offerAmount))
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            isOffering = false
        }
    }
}
