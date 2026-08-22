import SwiftUI
import UIKit // bottom safe-area inset lookup in LiquidTabBarOverlay

/// A floating pill tab bar using Apple's real system Liquid Glass material
/// (`.glassEffect`, configured via `Glass`). The first item (Home) is treated
/// specially: on a deep scroll-down it's the only item left standing, pinned
/// to the leading edge in a plain circle, while the rest scale/fade away.
public struct LiquidTabBar: View {
    @Binding var selection: Int
    let items: [LiquidTabItem]
    var tint: Color
    var glass: Glass
    var activeHighlight: Color
    let state: LiquidNavState

    @Namespace private var pillNamespace

    public init(
        selection: Binding<Int>,
        items: [LiquidTabItem],
        tint: Color = .white,
        glass: Glass = .regular,
        activeHighlight: Color = Color.white.opacity(0.22),
        state: LiquidNavState = .expanded
    ) {
        self._selection = selection
        self.items = items
        self.tint = tint
        self.glass = glass
        self.activeHighlight = activeHighlight
        self.state = state
    }

    private var isCompact: Bool { state != .expanded }

    /// Collapsed state uses equal horizontal/vertical padding so the single
    /// remaining (Home) cell hugs into a square frame instead of a wide rect —
    /// required for the corner radius below to resolve to a true circle rather
    /// than a short stadium.
    private var horizontalPadding: CGFloat { state == .collapsed ? 9 : 18 }
    private var verticalPadding: CGFloat { state == .collapsed ? 9 : 12 }

    /// `.concentric` computes each corner's radius relative to the enclosing
    /// container's actual corner curvature (matching how system sheets and
    /// popovers hug the screen's physical corners) — not an arbitrary pill.
    /// At the bar's ~40pt height this radius still clamps to a full stadium
    /// on typical devices, and to a true circle once the frame goes square
    /// in the collapsed state, since neither can exceed half the frame size.
    private var barShape: ConcentricRectangle {
        ConcentricRectangle(corners: .concentric, isUniform: true)
    }

    /// Every cell (not just the active one) is sized to this — a real tab
    /// bar's touch targets are all the same generous size, not shrunk to each
    /// icon's own small footprint. Square in collapsed state so the lone
    /// remaining (Home) cell forms a true circle rather than a short stadium.
    private var cellSize: CGSize {
        state == .collapsed ? CGSize(width: 40, height: 40) : CGSize(width: 48, height: 40)
    }

    public var body: some View {
        HStack(spacing: 16) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                if index == 0 || state != .collapsed {
                    cell(index: index, item: item)
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                }
            }
        }
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, verticalPadding)
        .glassEffect(glass, in: barShape)
        .fixedSize()
        .scaleEffect(isCompact ? 0.86 : 1, anchor: .center)
    }

    /// Equal breathing room, on every side, between the active-highlight
    /// capsule and the bar's own edge — the bar's own padding is asymmetric
    /// (wider side margins than top/bottom, since it's a horizontal pill), so
    /// matching the gap on every side requires growing the highlight itself
    /// by a different amount horizontally vs. vertically. Derived from the
    /// bar's padding so it stays correct if those values ever change; the
    /// touch-target `cellSize` itself is untouched.
    private let highlightGap: CGFloat = 8

    private var highlightSize: CGSize {
        CGSize(
            width: cellSize.width + 2 * (horizontalPadding - highlightGap),
            height: cellSize.height + 2 * (verticalPadding - highlightGap)
        )
    }

    private func cell(index: Int, item: LiquidTabItem) -> some View {
        let isActive = selection == index
        // Once collapsed to a single circle, the filled white glyph alone
        // indicates "active" — the highlight pill would just clutter a shape
        // that's already only ever showing Home.
        let showHighlight = isActive && state != .collapsed
        return Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                selection = index
            }
        } label: {
            LiquidIconView(item: item, isActive: isActive, tint: tint)
                .frame(width: cellSize.width, height: cellSize.height)
                .background {
                    if showHighlight {
                        Capsule()
                            .fill(activeHighlight)
                            .frame(width: highlightSize.width, height: highlightSize.height)
                            .matchedGeometryEffect(id: "activePill", in: pillNamespace)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The separate floating compose/post button — an accent-tinted interactive
/// glass circle, distinct from the bar's plain glass.
public struct LiquidComposeButton: View {
    var accent: Color
    var iconTint: Color
    let state: LiquidNavState
    var action: () -> Void

    public init(
        accent: Color = Color(red: 0.11, green: 0.55, blue: 1.0),
        iconTint: Color = .white,
        state: LiquidNavState = .expanded,
        action: @escaping () -> Void
    ) {
        self.accent = accent
        self.iconTint = iconTint
        self.state = state
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            LiquidIconShape(pathData: LiquidTabIcons.plus)
                .fill(iconTint, style: FillStyle(eoFill: true))
                .frame(width: 20, height: 20)
                .padding(15)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(accent).interactive(), in: Circle())
        .fixedSize()
        .scaleEffect(state == .expanded ? 1 : 0.86, anchor: .trailing)
    }
}

/// Hosts the floating bar/FAB over `content`. Takes `navState` as an explicit
/// value rather than reading `coordinator.state` reactively: a `@Published`
/// change on the coordinator reliably reached `LiquidScrollView` (confirmed
/// by instrumentation — `state` progressed expanded → compact → collapsed on
/// every scroll update, same `ObjectIdentifier` throughout) but never caused
/// this view to re-render, via `@StateObject` *or* `@ObservedObject`, inside
/// a `ViewModifier` *or* a plain `View`. Driving a real `@State` in the host
/// view (through `LiquidScrollCoordinator.onStateChange`) and passing that
/// down explicitly sidesteps whatever that reactivity gap is.
private struct LiquidTabBarOverlay<Content: View>: View {
    let coordinator: LiquidScrollCoordinator
    let navState: LiquidNavState
    let content: Content
    @Binding var selection: Int
    let items: [LiquidTabItem]
    var tint: Color
    var glass: Glass
    var showCompose: Bool
    var onCompose: (() -> Void)?

    /// Margin from the screen edges — used for the bar's leading/trailing/
    /// bottom insets, the collapsed Home circle's leading corner, and the
    /// compose circle's trailing corner.
    private let edgeMargin: CGFloat = 16
    /// Extra lift so the compose FAB floats above the wide expanded/compact
    /// bar; not needed once the bar has collapsed down to its own corner.
    private let composeFloatingLift: CGFloat = 80

    /// The real bottom safe-area inset, read directly from the key window.
    /// Wrapping `content` in a `GeometryReader` to get this same value instead
    /// broke hit-testing for every bar/FAB button except the first — the
    /// overlays rendered in the right visual place but stopped receiving
    /// touches there — so this sidesteps GeometryReader entirely for what is
    /// otherwise just a per-device constant.
    private var bottomSafeAreaInset: CGFloat {
        UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first?.safeAreaInsets.bottom ?? 0
    }

    var body: some View {
        let bottomInset = bottomSafeAreaInset
        content
            .environmentObject(coordinator)
            .overlay(alignment: .bottom) {
                HStack(spacing: 0) {
                    if navState != .collapsed {
                        Spacer(minLength: 0)
                    }
                    LiquidTabBar(
                        selection: $selection,
                        items: items,
                        tint: tint,
                        glass: glass,
                        state: navState
                    )
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, edgeMargin)
                .padding(.bottom, edgeMargin - bottomInset)
            }
            .overlay(alignment: .bottomTrailing) {
                if showCompose, let onCompose {
                    LiquidComposeButton(state: navState, action: onCompose)
                        .padding(.trailing, edgeMargin)
                        .padding(.bottom, edgeMargin - bottomInset + (navState == .collapsed ? 0 : composeFloatingLift))
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: showCompose)
    }
}

public extension View {
    /// Overlays a floating `LiquidTabBar` that reacts to scroll offsets
    /// reported by any `LiquidScrollView` inside `content`, plus an optional
    /// compose FAB. Expanded/compact, the bar is centered and the FAB floats
    /// above its trailing edge; once collapsed, the bar (now just Home) sits
    /// in the bottom-leading corner and the FAB drops to the bottom-trailing
    /// corner — both at the same margin the iOS dock uses from the screen edges.
    ///
    /// - Parameter coordinator: own this with `@StateObject` in your root view.
    /// - Parameter navState: a plain `@State` in that same root view, kept in
    ///   sync by setting `coordinator.onStateChange = { navState = $0 }` once
    ///   (e.g. in `.onAppear`). See the type's doc comment for why this
    ///   indirection exists instead of reading `coordinator.state` directly.
    /// - Parameter glass: the real system `Glass` configuration (`.regular`/`.clear`,
    ///   `.tint(_:)`, `.interactive()`) applied to the bar's material.
    /// - Parameter showCompose: whether the compose FAB is currently visible (e.g. only on Home).
    func liquidTabBar(
        selection: Binding<Int>,
        items: [LiquidTabItem],
        coordinator: LiquidScrollCoordinator,
        navState: LiquidNavState,
        tint: Color = .white,
        glass: Glass = .regular,
        showCompose: Bool = true,
        onCompose: (() -> Void)? = nil
    ) -> some View {
        LiquidTabBarOverlay(
            coordinator: coordinator,
            navState: navState,
            content: self,
            selection: selection,
            items: items,
            tint: tint,
            glass: glass,
            showCompose: showCompose,
            onCompose: onCompose
        )
    }
}
