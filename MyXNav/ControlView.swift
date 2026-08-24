//
//  ControlView.swift
//  MyXNav
//

import SwiftUI
import LiquidTabBar

/// Coordinates tab selection and hosts the `LiquidTabBar` over the active
/// tab's content.
///
/// This is the demo app, not the package — everything here is an *example* of
/// adopting `LiquidTabBar`, and nothing in it is required. In particular, the
/// per-tab behavior table below exists purely to show all four behaviors at
/// once; a real app would more often pass one behavior (or none at all, and
/// take the `.static` default) and be done.
struct ControlView: View {
    @State private var selectedTab = 0

    // MARK: - Per-tab configuration

    /// Behavior and compose-button visibility, per tab. Both are free choices
    /// the adopting app makes — the package never infers either from a tab's
    /// index, icon, or view, so any tab can use any behavior with or without a
    /// compose button.
    private struct TabConfig {
        let behavior: LiquidTabBarBehavior
        var showsCompose = false
    }

    /// Temporary wiring for capturing the README's demo GIFs — set back to
    /// `false` (and restore `tabConfigs` below) once recording is done.
    ///
    /// Beyond the tab layout it also holds the unread dot and badges on screen
    /// permanently. They normally clear about a second after you open a tab,
    /// which is correct behavior but would wipe them out of every clip.
    private let isRecordingDemoMedia = true

    /// Six combinations don't fit across five tabs, so recording takes two
    /// passes. Set this to `true` for the second one: Search gains a compose
    /// button, which is the only combination pass one can't show.
    ///
    /// Ignored unless `isRecordingDemoMedia` is also `true`.
    private let isSecondRecordingPass = true

    /// In the same order as `tabs` below: Home, Search, Notifications, Chat, Account.
    ///
    /// | Tab | Pass 1 → records | Pass 2 → records |
    /// | --- | --- | --- |
    /// | Home | `.collapsible` + compose → `collapsible-compose.gif` | unchanged |
    /// | Search | `.static` → `static.gif` | `.static` + compose → `static-compose.gif` |
    /// | Notifications | `.hideable` → `hideable.gif` | unchanged |
    /// | Chat | `.hideable` + compose → `hideable-compose.gif` | unchanged |
    /// | Account | `.collapsible` → `collapsible.gif` | unchanged |
    private var tabConfigs: [TabConfig] {
        guard isRecordingDemoMedia else {
            return [
                TabConfig(behavior: .collapsible, showsCompose: true),
                TabConfig(behavior: .static),
                TabConfig(behavior: .hideable),
                TabConfig(behavior: .hideable),
                TabConfig(behavior: .hideable, showsCompose: true)
            ]
        }
        return [
            TabConfig(behavior: .collapsible, showsCompose: true),
            TabConfig(behavior: .static, showsCompose: isSecondRecordingPass),
            TabConfig(behavior: .hideable),
            TabConfig(behavior: .hideable, showsCompose: true),
            TabConfig(behavior: .collapsible)
        ]
    }

    private var activeConfig: TabConfig {
        tabConfigs.indices.contains(selectedTab) ? tabConfigs[selectedTab] : TabConfig(behavior: .static)
    }

    // MARK: - Unread state

    /// Whether the timeline has posts the user hasn't seen — the plain blue
    /// dot, no count. Cleared by `markActiveTabSeen()` below once they've
    /// actually looked at Home, the same way X's timeline dot works.
    @State private var hasUnseenPosts = true

    /// Counted unread items, shown as numbered badges and cleared once the
    /// user opens the tab they belong to. `nil` means nothing to show.
    @State private var unreadNotifications: Int? = 1
    @State private var unreadMessages: Int? = 12

    /// The signed-in user's photo, rendered as the Account tab's icon.
    ///
    /// Left `nil` here because this demo has no sign-in or photo picker — the
    /// Account tab falls back to its outlined/filled glyph, which is exactly
    /// what `LiquidTabItem` does whenever no photo is available. Supply one
    /// and it takes over that tab's icon with no other changes needed:
    ///
    /// ```swift
    /// private var userPhoto: Image? { profile.avatar.map(Image.init(uiImage:)) }
    /// ```
    private var userPhoto: Image? { nil }

    // MARK: - Tabs

    private var tabs: [LiquidTabItem] {
        [
            LiquidTabItem(iconPath: LiquidTabIcons.home, hasNotification: hasUnseenPosts),
            LiquidTabItem(iconPath: LiquidTabIcons.search, thickerActiveStroke: true),
            LiquidTabItem(
                iconPath: LiquidTabIcons.notification,
                activePath: LiquidTabIcons.notificationFilled,
                badgeCount: unreadNotifications
            ),
            LiquidTabItem(iconPath: LiquidTabIcons.chat, badgeCount: unreadMessages),
            LiquidTabItem(
                iconPath: LiquidTabIcons.accountOutlined,
                iconNativeSize: LiquidTabIcons.accountNativeSize,
                activePath: LiquidTabIcons.accountFilled,
                avatarImage: userPhoto
            )
        ]
    }

    /// Plain `.regular` glass is fully backdrop-adaptive — over a bright image
    /// (including mid-animation while passing over one, not just while resting
    /// on it) it shifts light enough to wash out the white icons almost
    /// entirely. `Glass` has no other lever for this (`.regular`/`.clear`/
    /// `.identity`, `.tint(_:)`, and `.interactive()` are its entire public
    /// API), so some tint is the only way to stop it. `0.55` eliminated it
    /// fully but read as too heavy against this app's dark timeline; `0.35` is
    /// the settled middle ground.
    private let glass: Glass = .regular.tint(Color.black.opacity(0.35))

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            switch selectedTab {
            case 0: HomeFeedView()
            case 1: SearchView(showsSearchField: !isRecordingDemoMedia)
            case 2: NotificationsView()
            case 3: ChatView()
            default: AccountView()
            }
        }
        .preferredColorScheme(.dark)
        .liquidTabBar(
            selection: $selectedTab,
            items: tabs,
            behavior: activeConfig.behavior,
            glass: glass,
            showsCompose: activeConfig.showsCompose,
            onCompose: {
                // Compose/post action — wire up when the mockup defines the flow.
            }
        )
        .task(id: selectedTab) {
            await markActiveTabSeen()
        }
    }

    /// Clears the active tab's unread indicator once the user has actually had
    /// the tab open long enough to have seen it.
    ///
    /// The one-second delay is a stand-in for whatever "the user has seen this"
    /// really means in a given app — a feed reaching the top, a message list
    /// rendering, a read receipt coming back. `.task(id: selectedTab)` cancels
    /// this whenever the tab changes, so switching away before the delay
    /// elapses correctly leaves that tab's indicator untouched.
    ///
    /// The scale-down-and-vanish is `LiquidTabItem`'s own — flipping these
    /// values is all that's needed, no `withAnimation` here.
    private func markActiveTabSeen() async {
        // Indicators would otherwise vanish a second into every recording.
        guard !isRecordingDemoMedia else { return }

        try? await Task.sleep(for: .seconds(1))
        guard !Task.isCancelled else { return }

        switch selectedTab {
        case 0: hasUnseenPosts = false
        case 2: unreadNotifications = nil
        case 3: unreadMessages = nil
        default: break
        }
    }
}

#Preview {
    ControlView()
}
