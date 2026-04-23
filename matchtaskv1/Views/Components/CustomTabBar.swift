import SwiftUI

// MARK: - CustomTabBar
// 5-tab layout: Home, Activity, Post (center), Notifications, Profile.
// Icons only, no text. Center Post tab stands out. Deep navy + electric blue.
// Rule: No default iOS tab styling.

enum AppTab: Int, CaseIterable {
    case home = 0
    case activity = 1
    case post = 2
    case notifications = 3
    case profile = 4

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .activity: return "clock.fill"
        case .post: return "plus"
        case .notifications: return "bell.fill"
        case .profile: return "person.fill"
        }
    }
}

struct CustomTabBar: View {
    @Binding var selectedTab: AppTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.rawValue) { tab in
                tabButton(tab)
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.sm)
        .padding(.top, DesignTokens.Spacing.md)
        .padding(.bottom, DesignTokens.Spacing.lg)
        .background(DesignTokens.Colors.cardBackground)
        .overlay(
            Rectangle()
                .fill(DesignTokens.Colors.border)
                .frame(height: 1),
            alignment: .top
        )
        .shadow(color: DesignTokens.Shadow.tabBar().color, radius: DesignTokens.Shadow.tabBar().radius, x: 0, y: DesignTokens.Shadow.tabBar().y)
    }

    @ViewBuilder
    private func tabButton(_ tab: AppTab) -> some View {
        Button {
            selectedTab = tab
        } label: {
            if tab == .post {
                // Center Post tab — aligned with other icons
                ZStack {
                    Circle()
                        .fill(DesignTokens.Colors.accent)
                        .frame(width: 52, height: 52)
                        .shadow(color: DesignTokens.Colors.accent.opacity(0.4), radius: 8, x: 0, y: 4)
                    Image(systemName: tab.icon)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundColor(.white)
                }
            } else {
                Image(systemName: tab.icon)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundColor(selectedTab == tab ? DesignTokens.Colors.accent : DesignTokens.Colors.muted)
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    VStack {
        Spacer()
        CustomTabBar(selectedTab: .constant(.home))
    }
}
