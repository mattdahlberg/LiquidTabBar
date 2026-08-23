//
//  ControlView.swift
//  MyXNav
//

import SwiftUI
import LiquidTabBar

/// Coordinates tab selection and hosts the floating `LiquidTabBar` over the
/// active tab's scrollable content.
struct ControlView: View {
    /// Demo-only per-tab configuration — not part of the package's own API.
    /// `LiquidTabBar` itself never assumes which behavior or FAB visibility
    /// any given tab should use (the "developer chooses freely, never tied
    /// to icon or view" principle), so this demo now shows that off
    /// directly: every tab picks its own behavior and FAB visibility
    /// independently, rather than one behavior applying to the whole screen.
    /// `.static` is the one behavior with no dedicated handler at all — it's
    /// just the bar's natural resting state (`navState == .expanded`,
    /// `isBarHidden == false`) with scroll offset ignored entirely, so
    /// nothing ever moves it away from that.
    private enum DemoBehavior { case `static`, collapsible, hideable, classic }

    private struct TabBarConfig {
        let behavior: DemoBehavior
        let showsCompose: Bool
    }

    /// Home / Search / Notifications / Chat / Account, in `tabs` order below.
    private let tabBarConfigs: [TabBarConfig] = [
        TabBarConfig(behavior: .collapsible, showsCompose: true),
        TabBarConfig(behavior: .static, showsCompose: false),
        TabBarConfig(behavior: .hideable, showsCompose: false),
        TabBarConfig(behavior: .hideable, showsCompose: true),
        TabBarConfig(behavior: .classic, showsCompose: true)
    ]

    private var activeBehavior: DemoBehavior { tabBarConfigs[selectedTab].behavior }
    private var showCompose: Bool { tabBarConfigs[selectedTab].showsCompose }

    @State private var navState: LiquidNavState = .expanded
    @State private var isBarHidden = false
    @State private var selectedTab = 0

    /// Raw scroll-offset accumulation, turned into `navState`/`isBarHidden`
    /// by `handleScrollOffset(_:)` below — owned directly as `@State` on
    /// this view, with no intermediate class or `EnvironmentObject`. Shared
    /// across both behaviors since only one is ever active at a time.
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
    /// How far the user has to scroll down before `.hideable` slides the
    /// bar off-screen — no intermediate "compact" stage to dwell in like
    /// `.collapsible` has, so a single moderate threshold is enough.
    private let hideDistance: CGFloat = 80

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

    /// The one animation every scroll-driven transition in both behaviors
    /// shares — `.hideable` reuses this rather than its own tuned springs,
    /// since introducing separate hide/reveal timings turned out to be
    /// solving the wrong problem (see `handleHideableScroll` below).
    private let transitionAnimation = Animation.spring(response: 0.42, dampingFraction: 0.82)
    /// Just the second half of `.hideable`'s hide sequence — the bar
    /// sliding fully off-screen once already shrunk to `.compact`. Slower
    /// than `transitionAnimation` by request; the shrink and reveal keep
    /// the shared timing, only this slide got called out as too quick.
    private let hideSlideAnimation = Animation.spring(response: 0.6, dampingFraction: 0.82)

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
            showCompose: showCompose,
            onCollapsedTap: expandAndReset,
            isHidden: isBarHidden,
            isClassic: activeBehavior == .classic
        ) {
            // Compose/post action — wire up when the mockup defines the flow.
        }
        .onChange(of: selectedTab) {
            resetBarState()
        }
    }

    /// Each tab's behavior owns `navState`/`isBarHidden` independently, but
    /// they're the same shared `@State` underneath — without this, switching
    /// tabs could carry over e.g. a `.collapsed` `navState` left by Home into
    /// Search's `.static` bar, which has no scroll handler of its own to ever
    /// correct it. Run on every tab change so each tab's bar always starts
    /// from its natural resting state, regardless of what the previous tab
    /// left behind.
    private func resetBarState() {
        scrollAccumulator = 0
        lastScrollOffset = 0
        pendingScrollResync = false
        targetHidden = false
        hideSequenceID += 1
        withAnimation(transitionAnimation) {
            navState = .expanded
            isBarHidden = false
        }
    }

    private func expandAndReset() {
        pendingScrollResync = true
        scrollAccumulator = 0
        withAnimation(transitionAnimation) {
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

        switch activeBehavior {
        case .static:
            break
        case .collapsible:
            handleCollapsibleScroll(offsetY: offsetY, delta: delta)
        case .hideable:
            handleHideableScroll(offsetY: offsetY, delta: delta)
        case .classic:
            handleClassicScroll(offsetY: offsetY, delta: delta)
        }
    }

    private func handleCollapsibleScroll(offsetY: CGFloat, delta: CGFloat) {
        // While fully collapsed, any upward motion at all — even a slow,
        // small-delta drag that would never cross `upwardResetThreshold` —
        // should snap straight back to expanded, rather than requiring a
        // decisive upward flick before it registers.
        if navState == .collapsed, delta < 0 {
            scrollAccumulator = 0
            withAnimation(transitionAnimation) {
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
        withAnimation(transitionAnimation) {
            navState = newState
        }
    }

    /// The *intended* hidden/visible state, updated the instant a decision
    /// is made — unlike `isBarHidden`, which lags behind by `hideDelay`
    /// while hiding. Retriggering must be gated on this, not on
    /// `isBarHidden`: a single scroll gesture fires many callbacks (fling
    /// deceleration alone easily produces dozens), and every one of them
    /// arrives while `isBarHidden` is still `false` mid-delay. Comparing
    /// against `isBarHidden` there meant *every one* of those callbacks
    /// looked like a fresh decision, re-scheduling the delayed step from
    /// that new moment each time — so as long as any scroll noise kept
    /// arriving within any given `hideDelay` window, the pending hide could
    /// never survive long enough to fire at all. `targetHidden` reflects
    /// the decision immediately, so a second callback repeating the same
    /// decision is correctly seen as a no-op instead of a new one.
    @State private var targetHidden = false
    /// Bumped every time a hide/reveal decision is made, so a scheduled
    /// (delayed) step from an *earlier* decision can tell it's been
    /// superseded and skip itself — see `handleHideableScroll` below.
    @State private var hideSequenceID = 0
    /// Gap between the bar visibly settling at `.compact` and it actually
    /// sliding away — long enough to read as a genuine two-phase "shrink,
    /// then slide" rather than blurring into one motion.
    private let hideDelay: TimeInterval = 0.55

    /// `navState = .compact` reuses `LiquidTabBar`'s own existing,
    /// already-proven 0.86 scale (the exact one `.collapsible` uses) for the
    /// shrink, rather than a separate scale system — but setting it in the
    /// *same* transaction as `isHidden = true` turned out to still be
    /// invisible: both were animating over the same ~0.4s window, and since
    /// the bar ends that window fully off-screen, there's no resting state
    /// left to visually compare against — unlike the FAB, which stays
    /// on-screen and so shows its shrink just fine. The shrink has to
    /// actually *finish while still visible* to read as an effect at all,
    /// so hiding is now sequenced: shrink to `.compact` first (a real,
    /// standalone phase, on-screen the whole time — exactly what
    /// `.collapsible` itself looks like), then slide the already-shrunk bar
    /// away after `hideDelay`. Revealing has no such problem (the resting
    /// state afterward is fully visible and expanded), so it stays simultaneous.
    private func handleHideableScroll(offsetY: CGFloat, delta: CGFloat) {
        // Mirrors `.collapsible`'s own "any upward motion snaps back
        // immediately" behavior — while hidden, there's nothing on-screen
        // left to tap (unlike the collapsed circle), so a decisive reveal
        // on the very first sign of upward scroll is the only way back.
        if isBarHidden, delta < 0 {
            scrollAccumulator = 0
            targetHidden = false
            hideSequenceID += 1
            withAnimation(transitionAnimation) {
                isBarHidden = false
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

        let shouldHide = scrollAccumulator > hideDistance
        guard shouldHide != targetHidden else { return }
        targetHidden = shouldHide
        hideSequenceID += 1

        if shouldHide {
            withAnimation(transitionAnimation) {
                navState = .compact
            }
            let myID = hideSequenceID
            DispatchQueue.main.asyncAfter(deadline: .now() + hideDelay) {
                // A reveal (or another hide) came in before this fired —
                // that later action already owns the bar's state, so this
                // stale step just does nothing.
                guard self.hideSequenceID == myID else { return }
                withAnimation(self.hideSlideAnimation) {
                    self.isBarHidden = true
                }
            }
        } else {
            withAnimation(transitionAnimation) {
                isBarHidden = false
                navState = .expanded
            }
        }
    }

    /// `.classic`'s hide/reveal is `.hideable`'s exact mechanism minus the
    /// shrink phase — the footer never sets `navState`, just slides. A
    /// full-width bar visibly sliding away is already plainly noticeable on
    /// its own (unlike the pill's shrink, which needed the two-phase trick
    /// specifically because it was otherwise imperceptible next to the
    /// slide), and with no delayed step here, there's nothing for
    /// `hideSequenceID`/`targetHidden`'s retriggering guard to protect
    /// against — `isBarHidden` updates synchronously in the same
    /// `withAnimation` that decides to change it, so gating on it directly
    /// is safe here in a way it wasn't for the two-phase hide.
    private func handleClassicScroll(offsetY: CGFloat, delta: CGFloat) {
        if isBarHidden, delta < 0 {
            scrollAccumulator = 0
            withAnimation(hideSlideAnimation) {
                isBarHidden = false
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

        let shouldHide = scrollAccumulator > hideDistance
        guard shouldHide != isBarHidden else { return }
        withAnimation(hideSlideAnimation) {
            isBarHidden = shouldHide
        }
    }
}

#Preview {
    ControlView()
}
