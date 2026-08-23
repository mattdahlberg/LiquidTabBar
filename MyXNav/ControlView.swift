//
//  ControlView.swift
//  MyXNav
//

import SwiftUI
import LiquidTabBar

/// Coordinates tab selection and hosts the floating `LiquidTabBar` over the
/// active tab's scrollable content.
struct ControlView: View {
    @State private var navState: LiquidNavState = .expanded
    @State private var selectedTab = 0

    /// Raw scroll-offset accumulation, turned into `navState` by
    /// `handleScrollOffset(_:)` below — owned directly as `@State` on this
    /// view, with no intermediate class or `EnvironmentObject`.
    @State private var scrollAccumulator: CGFloat = 0
    @State private var lastScrollOffset: CGFloat = 0
    /// Set by `expandAndReset()` so the *next* scroll callback resyncs
    /// `lastScrollOffset` to wherever the feed actually is, instead of
    /// computing a delta against a stale value — the feed itself is still
    /// scrolled deep down when the user taps the collapsed icon, so naively
    /// resetting `lastScrollOffset` to 0 would make that next callback see
    /// a huge bogus delta and re-collapse immediately.
    @State private var pendingScrollResync = false

    private let topThreshold: CGFloat = 4
    private let upwardResetThreshold: CGFloat = 10
    private let compactDistance: CGFloat = 36
    /// Widened from 160 to 220 so the scaled-down compact state (the bar
    /// still showing all icons, just smaller) has a longer scroll-distance
    /// window before flipping to fully collapsed — more scrolling has to
    /// happen while compact, which reads as that state simply lasting longer.
    private let collapseDistance: CGFloat = 220

    /// Plain `.regular` glass is fully backdrop-adaptive — over a bright
    /// image (including mid-animation while passing over one, not just
    /// while resting on it) it shifts light enough to wash out the white
    /// icons almost entirely. `Glass` has no other lever for this (checked
    /// the SDK interface directly — `.regular`/`.clear`/`.identity`,
    /// `.tint(_:)`, and `.interactive()` are the entire public API), so some
    /// amount of tint is the only way to stop it. `0.55` fully eliminated it
    /// but read as too heavy/opaque against this app's own dark timeline;
    /// `0.35` is the settled middle ground — it still washes out slightly on
    /// slow scroll-downs specifically (the longer expanded→compact→collapsed
    /// animation gives the material a wider window to catch a bright image
    /// mid-transition than the near-instant collapsed→expanded snap does),
    /// accepted here as a rare edge case rather than chasing full elimination.
    private let glass: Glass = .regular.tint(Color.black.opacity(0.35))

    private let tabs: [LiquidTabItem] = [
        LiquidTabItem(iconPath: LiquidTabIcons.home, hasNotification: true),
        LiquidTabItem(iconPath: LiquidTabIcons.search, thickerActiveStroke: true),
        LiquidTabItem(
            iconPath: LiquidTabIcons.notification,
            activePath: LiquidTabIcons.notificationFilled,
            badgeCount: 1
        ),
        LiquidTabItem(iconPath: LiquidTabIcons.chat, badgeCount: 12),
        LiquidTabItem(
            iconPath: LiquidTabIcons.accountOutlined,
            iconNativeSize: LiquidTabIcons.accountNativeSize,
            activePath: LiquidTabIcons.accountFilled
        )
    ]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            switch selectedTab {
            case 0: HomeFeedView()
            case 1: SearchView()
            case 2: NotificationsView()
            case 3: ChatView()
            default: AccountView()
            }
        }
        .preferredColorScheme(.dark)
        .liquidTabBar(
            selection: $selectedTab,
            items: tabs,
            navState: navState,
            onScrollOffsetChange: { offsetY in
                handleScrollOffset(offsetY)
            },
            glass: glass,
            showCompose: selectedTab == 0,
            onCollapsedTap: expandAndReset
        ) {
            // Compose/post action — wire up when the mockup defines the flow.
        }
    }

    private func expandAndReset() {
        pendingScrollResync = true
        scrollAccumulator = 0
        withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
            navState = .expanded
        }
    }

    private func handleScrollOffset(_ offsetY: CGFloat) {
        if pendingScrollResync {
            lastScrollOffset = offsetY
            pendingScrollResync = false
            return
        }

        let delta = offsetY - lastScrollOffset
        lastScrollOffset = offsetY

        // While fully collapsed, any upward motion at all — even a slow,
        // small-delta drag that would never cross `upwardResetThreshold` —
        // should snap straight back to expanded, rather than requiring a
        // decisive upward flick before it registers.
        if navState == .collapsed, delta < 0 {
            scrollAccumulator = 0
            withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
                navState = .expanded
            }
            return
        }

        if offsetY <= topThreshold {
            scrollAccumulator = 0
        } else if delta > 0 {
            scrollAccumulator += delta
        } else if delta < -upwardResetThreshold {
            scrollAccumulator = 0
        }

        let newState: LiquidNavState
        if scrollAccumulator > collapseDistance {
            newState = .collapsed
        } else if scrollAccumulator > compactDistance {
            newState = .compact
        } else {
            newState = .expanded
        }

        guard newState != navState else { return }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
            navState = newState
        }
    }
}

#Preview {
    ControlView()
}
