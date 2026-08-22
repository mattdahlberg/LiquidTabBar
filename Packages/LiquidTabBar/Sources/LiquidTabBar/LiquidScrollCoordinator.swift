import SwiftUI

/// How much of the bar is showing, driven by scroll direction/distance.
public enum LiquidNavState: Equatable, Sendable {
    /// All items visible at full size.
    case expanded
    /// All items visible, scaled down slightly (a light scroll-down).
    case compact
    /// Only the first (Home) item remains, pinned to the leading edge.
    case collapsed
}

/// Turns raw scroll offset into a `LiquidNavState`, reporting changes via
/// `onStateChange` rather than `@Published` — pair with a `@State` in the
/// hosting view (see `View.liquidTabBar`).
@MainActor
public final class LiquidScrollCoordinator: ObservableObject {
    public var onStateChange: ((LiquidNavState) -> Void)?

    private let topThreshold: CGFloat = 4
    private let upwardResetThreshold: CGFloat = 10
    private let compactDistance: CGFloat = 36
    private let collapseDistance: CGFloat = 160

    private var state: LiquidNavState = .expanded
    private var lastOffset: CGFloat = 0
    private var downwardAccumulator: CGFloat = 0

    public init() {}

    public func handle(offsetY: CGFloat) {
        let delta = offsetY - lastOffset
        lastOffset = offsetY

        if offsetY <= topThreshold {
            downwardAccumulator = 0
            setState(.expanded)
            return
        }

        if delta > 0 {
            downwardAccumulator += delta
        } else if delta < -upwardResetThreshold {
            downwardAccumulator = 0
        }

        if downwardAccumulator > collapseDistance {
            setState(.collapsed)
        } else if downwardAccumulator > compactDistance {
            setState(.compact)
        } else {
            setState(.expanded)
        }
    }

    private func setState(_ newState: LiquidNavState) {
        guard newState != state else { return }
        state = newState
        onStateChange?(newState)
    }
}

/// Drop-in replacement for `ScrollView` that reports its vertical scroll
/// offset to the `LiquidScrollCoordinator` in the environment.
public struct LiquidScrollView<Content: View>: View {
    @EnvironmentObject private var coordinator: LiquidScrollCoordinator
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
            coordinator.handle(offsetY: newValue)
        }
    }
}
