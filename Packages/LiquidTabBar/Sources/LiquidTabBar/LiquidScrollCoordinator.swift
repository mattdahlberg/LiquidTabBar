import SwiftUI

/// How much of the bar is showing, driven by scroll direction/distance.
public enum LiquidNavState: Equatable, Sendable {
    /// All items visible at full size.
    case expanded
    /// All items visible, scaled down slightly (a light scroll-down).
    case compact
    /// Only the active item remains — whichever tab that happens to be —
    /// pinned to the leading edge as a plain circle.
    case collapsed
}

private struct LiquidScrollOffsetHandlerKey: EnvironmentKey {
    static let defaultValue: (@Sendable (CGFloat) -> Void)? = nil
}

extension EnvironmentValues {
    /// Installed by `.liquidTabBar(onScrollOffsetChange:)` so any
    /// `LiquidScrollView` inside `content` can report its offset straight up
    /// to the host view's own `@State` — a plain closure, not an
    /// `ObservableObject`. A `@Published`/`@StateObject`/`@ObservedObject`
    /// coordinator reliably received every scroll update (confirmed via
    /// instrumentation) but never caused the bar to re-render, across
    /// several attempts (`@StateObject` and `@ObservedObject`, in both a
    /// `ViewModifier` and a plain `View`). Routing the same value through a
    /// closure instead sidesteps that reactivity gap entirely.
    public var liquidScrollOffsetHandler: (@Sendable (CGFloat) -> Void)? {
        get { self[LiquidScrollOffsetHandlerKey.self] }
        set { self[LiquidScrollOffsetHandlerKey.self] = newValue }
    }
}

/// Drop-in replacement for `ScrollView` that reports its vertical scroll
/// offset to whatever handler `.liquidTabBar(...)` installed in the
/// environment.
public struct LiquidScrollView<Content: View>: View {
    @Environment(\.liquidScrollOffsetHandler) private var onOffsetChange
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        ScrollView {
            content
        }
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.y
        } action: { _, newValue in
            onOffsetChange?(newValue)
        }
    }
}
