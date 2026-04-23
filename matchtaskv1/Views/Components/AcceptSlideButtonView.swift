import SwiftUI

// MARK: - AcceptSlideButtonView
// Bold, brand-owned slide-to-confirm. Stripe + Uber feel. No default iOS components.
// Circular arrow handle, thick borders, inner inset. Physical commitment gesture.

enum AcceptSlideState {
    case `default`
    case sliding
    case completed  // Green checkmark, green circle, green slider
    case disabled
    case accepted
}

struct AcceptSlideButtonView: View {
    let title: String
    var amount: String? = nil
    let isPrimary: Bool
    var state: AcceptSlideState = .default
    let onConfirm: () -> Void

    // Optional: for amount editing (secondary button)
    var onAmountIncrement: (() -> Void)?
    var onAmountDecrement: (() -> Void)?
    var onAmountTap: (() -> Void)?

    /// Parent sets true during merge animation to keep slider in completed (green) state
    var showCompletedFromParent: Bool = false
    /// Called when checkmark appears — parent can start border fade earlier
    var onCompletedStateReached: (() -> Void)?

    @State private var progress: CGFloat = 0
    @State private var handleOffset: CGFloat = 0
    @State private var isPressed = false
    /// When true, show green checkmark, green circle, green slider (post-confirm animation)
    @State private var showCompletedAnimation = false

    private let slideThreshold: CGFloat = 0.88
    private let dragSensitivity: CGFloat = 280
    /// Circle fits inside pill outline (per design reference)
    private let handleSize: CGFloat = 56
    /// Both sliders use same height — taller (per design reference)
    private let sliderHeight: CGFloat = 76

    // Brand colors — dark navy border, light blue fill; green when completed
    private var borderColor: Color {
        (showCompletedAnimation || showCompletedFromParent) ? DesignTokens.Colors.success : DesignTokens.Colors.primary
    }

    private var innerBorderColor: Color {
        DesignTokens.Colors.primaryLight.opacity(0.5)
    }

    private var fillBackground: Color {
        if showCompletedAnimation || showCompletedFromParent { return DesignTokens.Colors.successSubtle }
        switch state {
        case .accepted:
            return DesignTokens.Colors.successSubtle
        case .default, .sliding, .completed, .disabled:
            return isPrimary ? DesignTokens.Colors.accentLight.opacity(0.6) : DesignTokens.Colors.accentLight.opacity(0.4)
        }
    }

    /// Circle matches pill background; green when completed
    private var handleFillColor: Color {
        (showCompletedAnimation || showCompletedFromParent) ? DesignTokens.Colors.success : fillBackground
    }

    private var textColor: Color {
        DesignTokens.Colors.textPrimary
    }

    private var height: CGFloat {
        sliderHeight
    }

    /// Pill/capsule shape — aligns perfectly with circular handle (per design reference)
    private var sliderCornerRadius: CGFloat {
        height / 2
    }

    /// Locked when checkmark appears — no going back (per design reference)
    private var isInteractive: Bool {
        !showCompletedAnimation && !showCompletedFromParent &&
        state != .disabled && state != .accepted && state != .completed
    }

    private var opacity: CGFloat {
        state == .disabled ? 0.6 : 1
    }

    var body: some View {
        GeometryReader { geo in
            // Inset so circle fits inside pill outline — same for both so circles align
            let leftPadding: CGFloat = 8
            let rightPadding: CGFloat = DesignTokens.Spacing.lg
            let trackWidth = geo.size.width
            let maxHandleTravel = trackWidth - handleSize - leftPadding - rightPadding

            ZStack(alignment: .leading) {
                // Outer pill with thick border + inner inset
                pillShape(trackWidth: trackWidth)
                    .overlay(
                        // Inner inset border
                        RoundedRectangle(cornerRadius: sliderCornerRadius)
                            .strokeBorder(innerBorderColor, lineWidth: 1)
                            .padding(2)
                    )
                    .overlay(
                        // Label only — text disappears as circle slides (masked by circle position)
                        HStack(alignment: .center, spacing: DesignTokens.Spacing.md) {
                            Color.clear
                                .frame(width: amount == nil ? handleSize : handleSize + DesignTokens.Spacing.sm)
                            if amount == nil {
                                Spacer(minLength: 0)
                                    .frame(maxWidth: 12)
                            }
                            labelContent
                            Spacer(minLength: 0)
                        }
                        .padding(.leading, leftPadding)
                        .padding(.trailing, rightPadding)
                        .mask(
                            // Text visible only to the right of circle — disappears as circle slides
                            GeometryReader { maskGeo in
                                HStack(spacing: 0) {
                                    Color.clear
                                        .frame(width: leftPadding + handleSize + min(handleOffset, maxHandleTravel))
                                    Rectangle().fill(.white)
                                        .frame(maxWidth: .infinity)
                                }
                            }
                        )
                    )
                    .overlay(
                        // Circle in separate layer — position fixed at leftPadding, independent of label
                        handleView
                            .offset(x: leftPadding + min(handleOffset, maxHandleTravel))
                            .gesture(
                                isInteractive ? DragGesture(minimumDistance: 2)
                                    .onChanged { value in
                                        isPressed = true
                                        let rawProgress = value.translation.width / dragSensitivity
                                        progress = min(1, max(0, rawProgress))
                                        handleOffset = progress * maxHandleTravel
                                    }
                                    .onEnded { _ in
                                        isPressed = false
                                        if progress >= slideThreshold {
                                            triggerConfirm(maxTravel: maxHandleTravel)
                                        } else {
                                            snapBack()
                                        }
                                    }
                                : nil
                            )
                        , alignment: .leading
                    )
            }
            .frame(height: height)
            .clipShape(RoundedRectangle(cornerRadius: sliderCornerRadius))
            .opacity(opacity)
            .scaleEffect(isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: isPressed)
        }
        .frame(height: height)
    }

    // MARK: - Pill Shape
    // Full pill/capsule — aligns with circular handle

    private func pillShape(trackWidth: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: sliderCornerRadius)
            .fill(fillBackground)
            .overlay(
                RoundedRectangle(cornerRadius: sliderCornerRadius)
                    .strokeBorder(borderColor, lineWidth: 2.5)
            )
            .shadow(color: .black.opacity(0.06), radius: 4, x: 0, y: 2)
    }

    // MARK: - Handle (Circular Arrow)

    private var handleView: some View {
        ZStack {
            Circle()
                .fill(handleFillColor)
                .overlay(
                    Circle()
                        .strokeBorder((showCompletedAnimation || showCompletedFromParent) ? DesignTokens.Colors.success.opacity(0.6) : innerBorderColor, lineWidth: 1)
                        .padding(2)
                )
                .overlay(
                    Circle()
                        .strokeBorder(borderColor, lineWidth: 2)
                )
                .frame(width: handleSize, height: handleSize)

            Image(systemName: (showCompletedAnimation || showCompletedFromParent) ? "checkmark" : "arrow.right")
                .font(.system(size: (showCompletedAnimation || showCompletedFromParent) ? 24 : 20, weight: .bold))
                .foregroundColor((showCompletedAnimation || showCompletedFromParent) ? DesignTokens.Colors.success : DesignTokens.Colors.primary)
        }
    }

    // MARK: - Label Content
    // Primary: text ~50% height. Secondary: smaller text + compact $X box; $X pushed right for full "Accept for"

    private var labelContent: some View {
        HStack(spacing: amount != nil ? DesignTokens.Spacing.xs : DesignTokens.Spacing.sm) {
            Text(title)
                .font(.system(size: amount == nil ? height * 0.5 : height * 0.32, weight: .bold))
                .foregroundColor(textColor)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)

            if let amount {
                // Amount box — tight to "for" text, no gap; fixedSize so number displays
                HStack(spacing: DesignTokens.Spacing.xxs) {
                    Button {
                        onAmountDecrement?()
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(textColor)
                            .frame(width: 20, height: 20)
                    }
                    .buttonStyle(.plain)

                    Button {
                        onAmountTap?()
                    } label: {
                        Text(amount)
                            .font(.system(size: height * 0.35, weight: .bold))
                            .foregroundColor(textColor)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, DesignTokens.Spacing.sm)
                            .padding(.vertical, DesignTokens.Spacing.xxs)
                            .background(DesignTokens.Colors.cardBackground.opacity(0.6))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .strokeBorder(borderColor.opacity(0.5), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)

                    Button {
                        onAmountIncrement?()
                    } label: {
                        Image(systemName: "chevron.up")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(textColor)
                            .frame(width: 20, height: 20)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Actions

    private func triggerConfirm(maxTravel: CGFloat) {
        // 1. Animate handle to max (text already disappearing via mask)
        withAnimation(.easeOut(duration: 0.2)) {
            progress = 1
            handleOffset = maxTravel
        }
        // 2. Replace arrow with checkmark, fade circle and slider to green
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            withAnimation(.easeOut(duration: 0.35)) {
                showCompletedAnimation = true
            }
            onCompletedStateReached?()
        }
        // 3. Notify parent to start merge — parent controls completed state via showCompletedFromParent
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            onConfirm()
        }
    }

    private func snapBack() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
            progress = 0
            handleOffset = 0
        }
    }
}
