import CoreGraphics

/// How the tab bar reacts (or doesn't) to the content scrolling underneath it.
///
/// `.static` is the default everywhere on purpose: dropping `.liquidTabBar(...)`
/// onto a view should never silently opt that view into motion the author
/// didn't ask for. Every other behavior is something you turn on explicitly,
/// per view, by passing `behavior:`.
///
/// ```swift
/// // Neutral by default — the bar just sits there.
/// MyView().liquidTabBar(selection: $tab, items: tabs)
///
/// // Opt in per view.
/// MyFeed().liquidTabBar(selection: $tab, items: tabs, behavior: .collapsible)
/// ```
public enum LiquidTabBarBehavior: String, CaseIterable, Sendable {
    /// Never reacts to scrolling — the bar stays fully expanded, always. The
    /// default, and the right starting point for most screens.
    case `static`

    /// Shrinks as the user scrolls down: full size → slightly scaled
    /// (`.compact`) → collapsed to just the active tab's icon in the
    /// bottom-leading corner. Scrolling up at all restores it immediately,
    /// and tapping the collapsed icon expands it again.
    case collapsible

    /// Slides the whole bar off the bottom of the screen on scroll down and
    /// back on scroll up. The bar shrinks to `.compact` first, then slides —
    /// a simultaneous shrink+slide is imperceptible, since the bar ends up
    /// off-screen with no resting state left to compare against.
    case hideable

    /// A traditional edge-to-edge footer instead of the floating pill, which
    /// slides away on scroll down like ``hideable``. Use ``classicStatic`` for
    /// the same footer without the hiding.
    case classic

    /// The ``classic`` footer with no scroll reactivity at all — the closest
    /// thing here to a stock `UITabBar`: pinned to the bottom edge, always
    /// visible. Stands to ``classic`` exactly as ``static`` stands to
    /// ``hideable``.
    case classicStatic

    /// Whether this behavior renders the edge-to-edge footer instead of the
    /// floating pill. Shape only — whether the bar *hides* is separate, and
    /// the two footer cases differ on exactly that.
    var usesClassicFooter: Bool { self == .classic || self == .classicStatic }

    /// Whether the bar ignores scrolling entirely.
    var isScrollInert: Bool { self == .static || self == .classicStatic }
}

/// Scroll-distance thresholds shared by every scroll-reactive behavior.
///
/// These are deliberately internal constants rather than public knobs: they're
/// tuned against each other (e.g. `compactDistance` has to sit well below
/// `collapseDistance` for `.compact` to be a state you actually dwell in), and
/// exposing them individually would invite combinations that read as broken.
enum LiquidScrollThresholds {
    /// Treated as "at the top" — resets accumulation so the bar always
    /// restores when the user returns to the top of the content.
    static let top: CGFloat = 4

    /// How decisive an upward scroll has to be before it resets downward
    /// accumulation. Small upward jitter during a downward fling shouldn't
    /// undo progress toward hiding.
    static let upwardReset: CGFloat = 10

    /// Downward distance before `.collapsible` shrinks to `.compact`.
    static let compact: CGFloat = 36

    /// Downward distance before `.collapsible` fully collapses. Deliberately
    /// far beyond ``compact`` so the scaled-down `.compact` state has a long
    /// window to live in, rather than flashing past on the way to collapsed.
    static let collapse: CGFloat = 220

    /// Downward distance before `.hideable`/`.classic` slide the bar away.
    /// A single moderate threshold is enough — unlike `.collapsible` there's
    /// no intermediate state to dwell in.
    static let hide: CGFloat = 80

    /// Cumulative *upward* distance before a hidden bar comes back.
    ///
    /// Deliberately not "any upward movement at all", which is what
    /// `.collapsible` can afford for its collapsed circle. A downward fling
    /// doesn't end cleanly: it settles with a long tail of small negative
    /// deltas (measured at roughly −1 to −2 points across ~20 callbacks, about
    /// 25 points total) that is not the user scrolling back up. Revealing on
    /// those made the bar hide and instantly return, reading as "it shrank but
    /// never hid." This sits comfortably above that tail while staying below
    /// ``hide``, so deliberately scrolling up always costs less than hiding
    /// did — and a flick clears it within a frame or two.
    static let reveal: CGFloat = 40
}
