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
    /// Called when the single visible icon is tapped while collapsed —
    /// there's only ever one cell showing then (the active tab itself), so
    /// any tap on it unambiguously means "take me back to the full bar."
    var onCollapsedTap: (() -> Void)?
    /// The `.classic` behavior: a plain, edge-to-edge fixed footer instead of
    /// the floating pill — same icons, same tap-to-select and badges, but a
    /// full-width `Rectangle()` glass background instead of `Capsule()`, no
    /// long-press-drag-to-reselect gesture (that geometry assumes fixed-size
    /// cells at known positions; classic's cells stretch to fill evenly, so
    /// it isn't a fit here), and no Pill highlight (a plain filled/outline
    /// icon difference is the traditional look). Sits alongside `state`
    /// rather than replacing it — `.classic` never uses the compact/collapsed
    /// shrink, but still needs `state` for badge simplification etc.
    var isClassic: Bool = false
    /// The FAB floats independently above this footer (see
    /// `LiquidTabBarOverlay`'s classic-specific lift) rather than the icon
    /// row making room for it — evenly-distributed icons shifting over to
    /// dodge the FAB read as a worse compromise than just separating the
    /// two vertically. This value only extends the glass *background* down
    /// to the true bottom edge; the icon row itself still sits above it,
    /// padded by this same amount so icons clear the home indicator.
    var classicBottomSafeAreaInset: CGFloat = 0

    /// When the current touch-down began — `nil` between touches. Used to
    /// hand-time the "long press" part of `cellDragGesture`.
    @State private var pressStart: Date?
    /// Which cell was active when this touch began — captured once at
    /// touch-down rather than re-read from the live `selection`, since
    /// `selection` itself changes as soon as the drag crosses into a new
    /// cell; gating against the live value meant the very first cell-change
    /// made every subsequent frame fail the "started on the active Pill"
    /// check, silently freezing the live re-select after just one step.
    @State private var dragOriginIndex: Int?
    /// The Pill's live x-position while a long-press-drag is in progress —
    /// `nil` when not dragging. While non-nil, the Pill tracks this value
    /// directly (no animation), so it follows the finger 1:1 instead of
    /// hopping between discrete cell positions with a spring in between.
    @State private var liveDragX: CGFloat?
    /// True from the moment a long-press-drag engages until release —
    /// drives the Pill's grow/retract (`highlightGap` shrinks from 8pt to
    /// 2pt while true) as the only feedback that a drag is now live.
    @State private var isLongPressActive = false
    /// Set the instant a long-press-drag engages, and checked by every
    /// cell's `Button.action` before it applies `selection = index`. A
    /// plain `.plain`-style `Button` fires its action on release even when
    /// the touch drifted well outside its own bounds first — so for a fast
    /// swipe (one that crosses `longPressThreshold` without ever pausing
    /// first), *both* `cellDragGesture.onEnded` (correctly resolving the
    /// release point) and the *origin* cell's `Button.action` (still firing,
    /// reasserting the cell the touch started on) would run for the same
    /// release, and whichever happened to apply last silently won — visible
    /// as the Pill snapping to the right place, then reverting back to
    /// where the touch began. This flag makes that race a no-op instead.
    @State private var suppressNextTap = false
    /// How long a touch must sit before the drag-to-reselect mode engages.
    /// Shorter means less finger travel happens before engagement, so the
    /// Pill's first live-tracked position is closer to where it was resting
    /// — a smaller, less noticeable jump rather than a visible "catch-up."
    private let longPressThreshold: TimeInterval = 0.10
    private let cellSpacing: CGFloat = 16
    /// Mirrors `selection`, except it only updates on a genuine commit — a
    /// plain tap, or a drag's release — never during a drag's live hover.
    /// The Pill and the bounce both track `selection` directly (so they
    /// preview live as you drag across cells), but each icon's own filled/
    /// outline artwork and full-vs-dimmed opacity key off this instead, so
    /// hovering past an icon doesn't flip it into its "selected" look before
    /// you've actually committed to it.
    @State private var committedSelection: Int

    public init(
        selection: Binding<Int>,
        items: [LiquidTabItem],
        tint: Color = .white,
        glass: Glass = .regular,
        activeHighlight: Color = Color.white.opacity(0.12),
        state: LiquidNavState = .expanded,
        onCollapsedTap: (() -> Void)? = nil,
        isClassic: Bool = false,
        classicBottomSafeAreaInset: CGFloat = 0
    ) {
        self._selection = selection
        self.items = items
        self.tint = tint
        self.glass = glass
        self.activeHighlight = activeHighlight
        self.state = state
        self.onCollapsedTap = onCollapsedTap
        self.isClassic = isClassic
        self.classicBottomSafeAreaInset = classicBottomSafeAreaInset
        self._committedSelection = State(initialValue: selection.wrappedValue)
    }

    private var isCompact: Bool { state != .expanded }

    /// Collapsed state uses equal horizontal/vertical padding so the single
    /// remaining (Home) cell hugs into a square frame instead of a wide rect.
    /// The 8pt value is chosen so the pre-scale frame (40 + 2*8 = 56) exactly
    /// matches `LiquidComposeButton`'s own pre-scale diameter (20pt icon + 2*18pt
    /// padding = 56), so after the shared 0.86 collapse scale both circles land
    /// on the same ~48pt diameter — testing a size closer to Apple's HIG
    /// 44x44pt minimum touch target than the previous 43pt.
    private var horizontalPadding: CGFloat { state == .collapsed ? 8 : 18 }
    private var verticalPadding: CGFloat { state == .collapsed ? 8 : 12 }

    /// `.concentric` computes each corner's radius relative to the enclosing
    /// container's actual corner curvature (matching how system sheets and
    /// popovers hug the screen's physical corners) — not an arbitrary pill.
    /// That reads correctly in the simulator, but real hardware testing
    /// showed it losing the radius mid-animation on *both* ends: the
    /// collapsed (single-icon) case settled into a visibly rectangular shape
    /// instead of a circle, and the wide expanded/compact stadium showed its
    /// bottom corners chamfered/beveled instead of smoothly rounded while
    /// animating between states. The Liquid Glass material's own corner
    /// rendering doesn't reliably keep pace with `.concentric`'s dynamic,
    /// container-relative radius while the frame itself is also animating.
    ///
    /// `Capsule()` fixes that — its radius is purely `min(width, height) / 2`,
    /// no external reference to recompute — and it already resolves to a true
    /// circle on its own once the frame goes square in the collapsed state,
    /// so there's no need to switch to a separate `Circle()` there. An
    /// earlier version *did* switch shapes conditionally (`Capsule()` vs
    /// `Circle()` via `AnyShape`), which fixed the corner-radius bug but
    /// introduced a worse one on hardware: the Liquid Glass material appears
    /// to tear down and rebuild its backing render layer whenever the shape's
    /// underlying *concrete type* changes, not just its parameters — visible
    /// as the entire bar fading out and back in partway through the
    /// collapse animation. Using the same `Capsule()` value in every state
    /// keeps the shape's type identity constant throughout, so the material
    /// itself never needs to be recreated.
    private var barShape: Capsule {
        Capsule()
    }

    /// Every cell (not just the active one) is sized to this — a real tab
    /// bar's touch targets are all the same generous size, not shrunk to each
    /// icon's own small footprint. Square in collapsed state so the lone
    /// remaining (Home) cell forms a true circle rather than a short stadium.
    private var cellSize: CGSize {
        state == .collapsed ? CGSize(width: 40, height: 40) : CGSize(width: 48, height: 40)
    }

    /// Indices actually laid out in the `HStack` right now — mirrors the
    /// `ForEach` filter below (all cells, except only the active one once
    /// collapsed — whichever tab that happens to be, not always Home).
    private var visibleIndices: [Int] {
        items.indices.filter { $0 == selection || state != .collapsed }
    }

    /// Each cell's frame relative to the `HStack`'s own top-left — computed
    /// directly from the fixed `cellSize`/`cellSpacing` layout rather than
    /// measured via `GeometryReader`/`PreferenceKey`: that approach fed
    /// children's geometry back into a state var this same view's `.gesture`
    /// depends on, which SwiftUI's attribute graph flagged as a genuine
    /// dependency cycle (visible in the console as "AttributeGraph: cycle
    /// detected") — and silently broke touch delivery instead of erroring.
    /// Since every cell is a uniform, known size in a plain `HStack`, the
    /// math is trivial and has no such cycle.
    private func cellFrame(for index: Int) -> CGRect? {
        guard let position = visibleIndices.firstIndex(of: index) else { return nil }
        let x = CGFloat(position) * (cellSize.width + cellSpacing)
        return CGRect(x: x, y: 0, width: cellSize.width, height: cellSize.height)
    }

    private func index(at point: CGPoint) -> Int? {
        visibleIndices.first { cellFrame(for: $0)?.contains(point) == true }
    }

    /// Nearest cell to an x-position by center distance, not containment —
    /// used to resolve a release that lands between two cells (or past the
    /// first/last one) to "whichever icon is closest," per the requested
    /// snap-on-release behavior.
    private func closestIndex(toX x: CGFloat) -> Int? {
        visibleIndices.min { a, b in
            let da = abs((cellFrame(for: a)?.midX ?? .infinity) - x)
            let db = abs((cellFrame(for: b)?.midX ?? .infinity) - x)
            return da < db
        }
    }

    /// Keeps the live-dragged Pill from overshooting past the first/last
    /// cell's own center when the finger drags beyond the bar's ends.
    private func clampedDragX(_ x: CGFloat) -> CGFloat {
        guard let firstX = visibleIndices.first.flatMap({ cellFrame(for: $0)?.midX }),
              let lastX = visibleIndices.last.flatMap({ cellFrame(for: $0)?.midX }) else { return x }
        return min(max(x, firstX), lastX)
    }

    private let barCoordinateSpace = "LiquidTabBar.cells"

    public var body: some View {
        if isClassic {
            classicBody
        } else {
            pillBody
        }
    }

    private var pillBody: some View {
        HStack(spacing: cellSpacing) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                if index == selection || state != .collapsed {
                    cell(index: index, item: item)
                        .transition(
                            // Reappearing (e.g. re-expanding) still eases in
                            // with a scale+fade — but disappearing icons, at
                            // the exact moment compact flips to collapsed,
                            // used to share that same fade-out timing and
                            // read as a distracting lingering trail. A near-
                            // instant (0.01s) removal fixed that, but next to
                            // the bar's own ~0.4s spring reflow it read as an
                            // abrupt "pop" — a quick eased fade instead lands
                            // between those two extremes: fast enough to not
                            // distract, but not a jarring hard cut.
                            .asymmetric(
                                insertion: .scale(scale: 0.4).combined(with: .opacity),
                                removal: .opacity.animation(.easeOut(duration: 0.15))
                            )
                        )
                }
            }
        }
        .overlay(alignment: .topLeading) { pill }
        .coordinateSpace(name: barCoordinateSpace)
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, verticalPadding)
        .glassEffect(glass, in: barShape)
        .fixedSize()
        .scaleEffect(isCompact ? 0.86 : 1, anchor: .center)
    }

    /// Evenly-distributed cells (`.frame(maxWidth: .infinity)` each) across
    /// the full screen width — the traditional tab-bar layout. Several other
    /// spacings were tried (a fixed-width/`cellSpacing` version mirroring the
    /// pill's metrics, a version brought in from the edges by a fixed inset),
    /// but none of them beat this original, full-width distribution — settled
    /// back on it after repeated on-device comparisons found nothing better.
    ///
    /// The icon row's own frame is untouched by `classicBottomSafeAreaInset`
    /// — it stays exactly where it always sat, clear of the home indicator
    /// (an intervening down-nudge was tried and then removed again — the
    /// original position was correct). The background material instead lives
    /// on a separately-sized `Rectangle()` placed as a top-aligned
    /// `.background`, made taller than the icon row by that same inset so it
    /// overflows downward past it, and stays full-width regardless of the
    /// icon row's own horizontal inset. A background overflowing its host
    /// view is pure rendering — SwiftUI doesn't clip or reposition it for
    /// safe-area reasons the way it would an actual sized frame — so it
    /// reaches the true bottom edge without needing `.ignoresSafeArea` on
    /// this view or its container to cooperate (an earlier version relied on
    /// `.ignoresSafeArea(edges: .bottom)` plus extra padding on the
    /// foreground frame itself; the overlay's own `.overlay(alignment:
    /// .bottom)` placement still reserved space for the safe area regardless,
    /// leaving the same gap it does here without this fix — confirmed by the
    /// user's on-device screenshot).
    ///
    /// Deliberately *not* `.glassEffect` here, unlike every other bar in this
    /// package — real Liquid Glass's refraction/lensing is driven by surface
    /// curvature, and this footer is a full-width rectangle with sharp,
    /// unrounded corners, so it has none to bend light through. On-device
    /// testing confirmed that reads as flat and washed out, not a rendering
    /// bug to fix (the pill's `Capsule()` isn't affected — its curvature is
    /// exactly what makes the effect work there). `.ultraThinMaterial` is the
    /// same backdrop-blur family iOS tab bars used before Liquid Glass
    /// existed, gives independent control over the look without fighting a
    /// refraction model that doesn't suit this shape, and only replaces this
    /// one `Rectangle()` — `pillBody` still uses real `.glassEffect(glass:in:)`
    /// unchanged, so `.collapsible`/`.hideable`'s pill is untouched by this.
    private var classicBody: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                classicCell(index: index, item: item)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, verticalPadding)
        .frame(maxWidth: .infinity)
        .background(alignment: .top) {
            Rectangle()
                .fill(.ultraThinMaterial)
                .frame(height: verticalPadding * 2 + cellSize.height + classicBottomSafeAreaInset)
        }
    }

    /// A plain tap-to-select cell for `.classic` — no long-press-drag (that
    /// gesture's geometry assumes fixed-size cells at computed positions;
    /// classic's cells stretch to fill evenly, so it isn't a fit here), no
    /// Pill highlight (a plain filled/outline icon difference is the
    /// traditional look).
    private func classicCell(index: Int, item: LiquidTabItem) -> some View {
        let isActive = selection == index
        return Button {
            withAnimation(.spring(response: 0.18, dampingFraction: 0.82)) {
                selection = index
                committedSelection = index
            }
        } label: {
            LiquidIconView(
                item: item,
                isActive: isActive,
                isVisuallySelected: isActive,
                tint: tint,
                useCompactBadge: false
            )
                .frame(height: cellSize.height)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The single free-floating Pill, positioned by `.position` rather than
    /// per-cell `matchedGeometryEffect` — while a drag is live it tracks
    /// `liveDragX` with no animation (1:1 with the finger); otherwise it
    /// tracks the selected cell's own center, animated. Hidden once
    /// collapsed, matching the existing "filled icon alone is enough" call.
    @ViewBuilder private var pill: some View {
        if state != .collapsed, let activeFrame = cellFrame(for: selection) {
            Capsule()
                .fill(activeHighlight)
                .frame(width: highlightSize.width, height: highlightSize.height)
                .position(x: liveDragX ?? activeFrame.midX, y: activeFrame.midY)
                .allowsHitTesting(false)
        }
    }

    /// Long-press on the active Pill, then drag across the other cells to
    /// re-select live — Control-Center-slider style. Attached via
    /// `.simultaneousGesture` directly on each cell's `Button` (the
    /// documented-safe way to pair a `Button` with a competing recognizer)
    /// rather than on an ancestor of the `Button`s.
    private var cellDragGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(barCoordinateSpace))
            .onChanged { drag in
                if pressStart == nil {
                    pressStart = Date()
                    dragOriginIndex = selection
                    suppressNextTap = false
                    // A real timer, not a re-check on the next `onChanged` —
                    // a *stationary* hold never produces another `onChanged`
                    // call at all (no movement = no gesture update), so
                    // engagement would otherwise only ever get noticed once
                    // the finger actually started moving — by which point
                    // it had often already crossed into the next cell,
                    // making the origin cell's own hover-scale too brief to
                    // ever see. Scheduling it directly off touch-down means
                    // the origin cell reliably gets its hover-scale too.
                    let originIndex = selection
                    DispatchQueue.main.asyncAfter(deadline: .now() + longPressThreshold) {
                        guard pressStart != nil, dragOriginIndex == originIndex, !isLongPressActive else { return }
                        suppressNextTap = true
                        withAnimation(.spring(response: 0.22, dampingFraction: 0.75)) {
                            isLongPressActive = true
                        }
                    }
                }
                guard isLongPressActive,
                      let originIndex = dragOriginIndex,
                      let activeFrame = cellFrame(for: originIndex),
                      activeFrame.contains(drag.startLocation) else { return }

                // `disablesAnimations` — not just an absent `withAnimation` —
                // because leaving this to "no explicit animation" measurably
                // wasn't enough: the Pill only ever visibly caught up on
                // release instead of tracking the finger. This forces the
                // update through with zero animation regardless of any
                // ambient transaction, so the Pill moves the instant the
                // finger does. Scoped to *just* `liveDragX` — `selection`
                // used to be set in here too, which also silently forced
                // off the icon's own grow animation as a side effect (it
                // shares this same transaction), leaving it snapping to
                // peak scale instead of easing up to it.
                let x = clampedDragX(drag.location.x)
                let nearest = closestIndex(toX: x)
                let crossedToNewCell = nearest != nil && nearest != selection
                if crossedToNewCell {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
                var noAnim = Transaction()
                noAnim.disablesAnimations = true
                withTransaction(noAnim) {
                    liveDragX = x
                }
                if crossedToNewCell, let nearest {
                    selection = nearest
                }
            }
            .onEnded { drag in
                defer {
                    pressStart = nil
                    dragOriginIndex = nil
                }
                // Not a long-press-drag (just a quick tap) — the `Button`'s
                // own action already handles selection with its own, faster
                // animation; nothing further to do here.
                guard isLongPressActive else { return }
                let finalIndex = closestIndex(toX: liveDragX ?? drag.location.x) ?? selection
                if finalIndex != selection {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                    selection = finalIndex
                    committedSelection = finalIndex
                    liveDragX = nil
                    isLongPressActive = false
                }
            }
    }

    /// Breathing room between the Pill and the bar's own edge on every
    /// side (see `highlightSize` below) — shrinks from its 8pt resting
    /// value to 2pt while a long-press-drag is active, growing the Pill
    /// as the tactile cue that the drag-to-reselect mode has engaged, then
    /// retracting back to 8pt the moment the touch is released.
    private var highlightGap: CGFloat { isLongPressActive ? 2 : 8 }

    private var highlightSize: CGSize {
        CGSize(
            width: cellSize.width + 2 * (horizontalPadding - highlightGap),
            height: cellSize.height + 2 * (verticalPadding - highlightGap)
        )
    }

    private func cell(index: Int, item: LiquidTabItem) -> some View {
        let isActive = selection == index
        let isVisuallySelected = committedSelection == index
        let isDragHovering = isLongPressActive && isActive
        return Button {
            guard !suppressNextTap else { return }
            if state == .collapsed {
                onCollapsedTap?()
                return
            }
            withAnimation(.spring(response: 0.18, dampingFraction: 0.82)) {
                selection = index
                committedSelection = index
            }
        } label: {
            LiquidIconView(
                item: item,
                isActive: isActive,
                isVisuallySelected: isVisuallySelected,
                isDragHovering: isDragHovering,
                tint: tint,
                allowsPopAnimation: state != .collapsed,
                useCompactBadge: state != .expanded
            )
                .frame(width: cellSize.width, height: cellSize.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(cellDragGesture)
    }
}

extension LiquidTabBar {
    /// The bar's actual on-screen corner radius at a given state, after its
    /// own `.scaleEffect` — `Capsule()`/`Circle()` both clamp their radius to
    /// half of the (possibly scaled-down) height at these dimensions, so this
    /// is just that, matching what genuinely gets rendered. `LiquidTabBarOverlay`
    /// uses this to *derive* the correct edge margin at each state, rather
    /// than a separately hand-picked constant per state.
    static func effectiveCornerRadius(for state: LiquidNavState) -> CGFloat {
        let cellHeight: CGFloat = 40
        let verticalPadding: CGFloat = state == .collapsed ? 8 : 12
        let scale: CGFloat = state == .expanded ? 1 : 0.86
        return (cellHeight + 2 * verticalPadding) / 2 * scale
    }
}

/// The separate floating compose/post button — an accent-tinted interactive
/// glass circle, distinct from the bar's plain glass.
public struct LiquidComposeButton: View {
    var accent: Color
    var iconTint: Color
    /// True whenever the bar isn't showing its full expanded look — either
    /// `.collapsible` has shrunk it (`navState != .expanded`) or `.hideable`
    /// has hidden it (`isHidden`). Either way the FAB gives the same single
    /// response: scale down and settle into the bottom-trailing corner. A
    /// plain `Bool` rather than `LiquidNavState` since the FAB never actually
    /// distinguished compact from collapsed — only expanded vs. not — and
    /// this keeps it decoupled from a bar-specific state model that
    /// `.hideable` has no other reason to depend on.
    var isCompact: Bool
    var action: () -> Void

    public init(
        accent: Color = Color(red: 29.0 / 255, green: 155.0 / 255, blue: 240.0 / 255),
        iconTint: Color = .white,
        isCompact: Bool = false,
        action: @escaping () -> Void
    ) {
        self.accent = accent
        self.iconTint = iconTint
        self.isCompact = isCompact
        self.action = action
    }

    /// 15pt at full size (unchanged — 20 + 2*15 = 50pt) vs 18pt compact
    /// (20 + 2*18 = 56pt, landing on ~48pt after the 0.86 scale, matching
    /// `LiquidTabBar`'s own collapsed circle).
    private var iconPadding: CGFloat { isCompact ? 18 : 15 }

    public var body: some View {
        Button(action: action) {
            LiquidIconShape(pathData: LiquidTabIcons.plus)
                .fill(iconTint, style: FillStyle(eoFill: true))
                .frame(width: 20, height: 20)
                .padding(iconPadding)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(accent).interactive(), in: Circle())
        .fixedSize()
        .scaleEffect(isCompact ? 0.86 : 1, anchor: .trailing)
    }
}

/// Hosts the floating bar/FAB over `content`. Takes `navState` as a plain
/// value parameter, owned as `@State` by the host view and passed straight
/// through — the same pattern the bar's own drag gesture already relies on
/// elsewhere in this file, and the one that reliably re-renders.
private struct LiquidTabBarOverlay<Content: View>: View {
    let navState: LiquidNavState
    let content: Content
    @Binding var selection: Int
    let items: [LiquidTabItem]
    var onScrollOffsetChange: (@Sendable (CGFloat) -> Void)?
    var tint: Color
    var glass: Glass
    var showCompose: Bool
    var onCompose: (() -> Void)?
    var onCollapsedTap: (() -> Void)?
    /// The `.classic` behavior: renders `LiquidTabBar` as a flush,
    /// edge-to-edge footer instead of the floating pill — no side margins,
    /// no `Spacer`-based centering. The glass background itself extends all
    /// the way to the true bottom edge (like a real system tab bar), while
    /// the icon row stays padded clear of the home indicator internally —
    /// see `LiquidTabBar.classicBottomSafeAreaInset`. The FAB gets its own,
    /// larger lift in this mode (`classicComposeLift`) so it clears the
    /// now-taller footer with real vertical breathing room above the last
    /// icon, rather than the icon row shifting over to dodge it.
    var isClassic: Bool = false
    /// Drives the `.hideable` behavior's slide off/on-screen. The shrink
    /// that happens alongside it isn't a separate mechanism — the host view
    /// gets that for free by also setting `navState = .compact` while
    /// hiding, reusing `LiquidTabBar`'s own existing, already-proven 0.86
    /// shrink (the same one `.collapsible` uses) rather than a second,
    /// parallel scale system. An earlier version *did* add an independent
    /// `hideScale`/`.scaleEffect` here, tuned separately from `.collapsible`'s
    /// — it was unreliable (invisible on the bar, over-compounded on the
    /// FAB) exactly because it duplicated a mechanism that already existed
    /// and already worked, instead of reusing it.
    var isHidden: Bool = false

    /// Comfortably larger than any realistic bar height + edge margin +
    /// bottom safe area combined, so it's guaranteed to clear the screen
    /// entirely rather than being tuned to an exact device-specific value.
    private let hiddenOffset: CGFloat = 250

    /// Calibrated once from the expanded state's own hand-tuned 20pt
    /// margin: referenceConcentricRadius = 20 (that margin) + 32 (the
    /// expanded bar's own corner radius) = 52. From here on treated as a
    /// fixed "effective device corner radius," so every other state's
    /// margin is *derived* — margin = referenceConcentricRadius minus that
    /// state's own corner radius — instead of a separately hand-picked
    /// constant. That keeps the bar genuinely concentric (its corner arc
    /// sharing the same center as the screen's own corner arc), not just
    /// visually pill-shaped, as new states (e.g. collapsed) are added:
    /// a smaller bar needs proportionally *more* margin to still share
    /// that same center, exactly like Instagram's tab bar moving up as it
    /// shrinks on scroll.
    private let referenceConcentricRadius: CGFloat = 52

    /// Margin from the screen edges — used for the bar's leading/trailing/
    /// bottom insets, the collapsed Home circle's leading corner, and the
    /// compose circle's trailing corner.
    private func edgeMargin(for state: LiquidNavState) -> CGFloat {
        referenceConcentricRadius - LiquidTabBar.effectiveCornerRadius(for: state)
    }
    /// Extra lift so the compose FAB floats above the wide expanded/compact
    /// bar; not needed once the bar has collapsed down to its own corner.
    private let composeFloatingLift: CGFloat = 80

    /// `.classic`'s footer is both full-width *and* taller than the pill (its
    /// glass now extends all the way through the bottom safe area, matching a
    /// real system tab bar's ~83pt total height on Home-Indicator devices —
    /// 49pt content + 34pt safe area), so the pill's 80pt lift left the FAB
    /// only a couple points above the icon row — enough to visually overlap
    /// the last (Account) icon. Rejected fix: shifting the icons over to make
    /// room — the user was explicit that's a bad look for evenly-distributed
    /// tab items. This larger, classic-only lift instead gives the FAB real
    /// clearance above the row while leaving icon layout untouched.
    private let classicComposeLift: CGFloat = 100

    /// The FAB's one consistent response to *either* behavior shrinking or
    /// hiding the bar: scale down and settle into the bottom-trailing
    /// corner — never off-screen with the bar itself, even under
    /// `.hideable`. `isHidden` is treated the same as `navState == .collapsed`
    /// for exactly this reason. `.classic` opts out entirely — its FAB stays
    /// full size always, since `.classic` never shrinks its own bar either;
    /// a scale-down here would be the one element on this footer that still
    /// visually "collapses," which reads as inconsistent with a fixed footer.
    private var composeIsCompact: Bool {
        guard !isClassic else { return false }
        return navState != .expanded || isHidden
    }
    private var composeEdgeMargin: CGFloat {
        // The `.collapsed`-derived margin is calibrated for the shrunk
        // circle's smaller radius staying concentric with the screen corner
        // — not meaningful for `.classic`'s FAB, which never shrinks, so it
        // always uses the same expanded margin regardless of `isHidden`.
        guard !isClassic else { return edgeMargin(for: .expanded) }
        return edgeMargin(for: isHidden ? .collapsed : navState)
    }
    private var composeBottomLift: CGFloat {
        guard navState != .collapsed, !isHidden else { return 0 }
        return isClassic ? classicComposeLift : composeFloatingLift
    }

    /// The real bottom safe-area inset, read directly from the key window.
    /// Wrapping `content` in a `GeometryReader` to get this same value instead
    /// broke hit-testing for every bar/FAB button except the first — the
    /// overlays rendered in the right visual place but stopped receiving
    /// touches there. Reading `UIApplication.shared` live from inside `body`
    /// (recomputed on every render) turned out to be worse: it wedged
    /// SwiftUI's own update graph, silently freezing this view's rendering
    /// against any further `navState` changes for the rest of the session —
    /// confirmed by bisection, and consistent with `AttributeGraph: cycle
    /// detected` appearing in the console the instant this property was read
    /// from `body`. Capturing it once into `@State`, off the render path,
    /// avoids both problems — it's a per-device constant in practice anyway.
    @State private var bottomInset: CGFloat = 0

    private func readBottomSafeAreaInset() -> CGFloat {
        UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first?.safeAreaInsets.bottom ?? 0
    }

    var body: some View {
        content
            .environment(\.liquidScrollOffsetHandler, onScrollOffsetChange)
            .onAppear {
                bottomInset = readBottomSafeAreaInset()
            }
            .overlay(alignment: .bottom) {
                if isClassic {
                    LiquidTabBar(
                        selection: $selection,
                        items: items,
                        tint: tint,
                        glass: glass,
                        state: navState,
                        onCollapsedTap: onCollapsedTap,
                        isClassic: true,
                        classicBottomSafeAreaInset: bottomInset
                    )
                    .offset(y: isHidden ? hiddenOffset : 0)
                } else {
                    HStack(spacing: 0) {
                        if navState != .collapsed {
                            Spacer(minLength: 0)
                        }
                        LiquidTabBar(
                            selection: $selection,
                            items: items,
                            tint: tint,
                            glass: glass,
                            state: navState,
                            onCollapsedTap: onCollapsedTap
                        )
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, edgeMargin(for: navState))
                    .padding(.bottom, edgeMargin(for: navState) - bottomInset)
                    .offset(y: isHidden ? hiddenOffset : 0)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if showCompose, let onCompose {
                    LiquidComposeButton(isCompact: composeIsCompact, action: onCompose)
                        .padding(.trailing, composeEdgeMargin)
                        .padding(.bottom, composeEdgeMargin - bottomInset + composeBottomLift)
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
    /// - Parameter navState: a plain `@State` in your root view — flip it in
    ///   response to `onScrollOffsetChange`.
    /// - Parameter onScrollOffsetChange: called with the vertical scroll
    ///   offset reported by any `LiquidScrollView` inside `content`; turn
    ///   this into a `LiquidNavState` and write it back to `navState`.
    /// - Parameter glass: the real system `Glass` configuration (`.regular`/`.clear`,
    ///   `.tint(_:)`, `.interactive()`) applied to the bar's material.
    /// - Parameter showCompose: whether the compose FAB is currently visible (e.g. only on Home).
    /// - Parameter onCollapsedTap: called when the collapsed bar's single
    ///   (active-tab) icon is tapped — use it to flip `navState` back to
    ///   `.expanded` and reset whatever scroll-accumulation drove it to
    ///   `.collapsed`, so the cycle can happen again.
    /// - Parameter isHidden: the `.hideable` behavior — when true, the bar
    ///   and FAB translate straight down off-screen as a unit (no size or
    ///   shape change, unlike `.collapsible`); when false they're back in
    ///   place. Independent of `navState` — a tab could in principle drive
    ///   both at once, though no current behavior does.
    /// - Parameter isClassic: the `.classic` behavior — renders the bar as a
    ///   plain, edge-to-edge fixed footer instead of the floating pill. Not
    ///   meant to be freely combined with `.collapsible`'s `navState`
    ///   shrinking (the classic footer never shrinks), but composes fine
    ///   with `.hideable`'s `isHidden` slide.
    func liquidTabBar(
        selection: Binding<Int>,
        items: [LiquidTabItem],
        navState: LiquidNavState,
        onScrollOffsetChange: (@Sendable (CGFloat) -> Void)? = nil,
        tint: Color = .white,
        glass: Glass = .regular,
        showCompose: Bool = true,
        onCollapsedTap: (() -> Void)? = nil,
        isHidden: Bool = false,
        isClassic: Bool = false,
        onCompose: (() -> Void)? = nil
    ) -> some View {
        LiquidTabBarOverlay(
            navState: navState,
            content: self,
            selection: selection,
            items: items,
            onScrollOffsetChange: onScrollOffsetChange,
            tint: tint,
            glass: glass,
            showCompose: showCompose,
            onCompose: onCompose,
            onCollapsedTap: onCollapsedTap,
            isClassic: isClassic,
            isHidden: isHidden
        )
    }
}
