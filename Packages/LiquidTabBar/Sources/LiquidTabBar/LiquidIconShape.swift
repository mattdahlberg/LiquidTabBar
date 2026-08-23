import SwiftUI

extension View {
    /// The 24->32->24-style one-shot pulse, factored out so the icon glyph
    /// and its badge/dot can share identical timing while each scales
    /// around its own anchor rather than the ZStack's combined center.
    func liquidBounce(trigger: Int, peakScale: CGFloat, anchor: UnitPoint = .center) -> some View {
        phaseAnimator([false, true, false], trigger: trigger) { content, phase in
            content.scaleEffect(phase ? peakScale : 1, anchor: anchor)
        } animation: { phase in
            phase ? .easeOut(duration: 0.15) : .easeIn(duration: 0.15)
        }
    }
}

/// Renders SVG path data scaled and centered to fit its frame.
public struct LiquidIconShape: Shape {
    enum RenderMode {
        /// The full path as authored (typically two nested contours forming a
        /// hollow "line icon" look when filled even-odd).
        case asAuthored
        /// Only the largest-area subpath — i.e. the outer silhouette of a
        /// line-icon built from nested contours — filled solid. A single
        /// simple contour has no fill-rule ambiguity, so this reliably gives a
        /// solid glyph without needing separate "filled" artwork.
        case solidOuterContour
    }

    let pathData: String
    let nativeSize: CGSize
    var renderMode: RenderMode

    public init(pathData: String, nativeSize: CGSize = CGSize(width: 24, height: 24)) {
        self.pathData = pathData
        self.nativeSize = nativeSize
        self.renderMode = .asAuthored
    }

    init(pathData: String, nativeSize: CGSize = CGSize(width: 24, height: 24), renderMode: RenderMode) {
        self.pathData = pathData
        self.nativeSize = nativeSize
        self.renderMode = renderMode
    }

    public func path(in rect: CGRect) -> Path {
        let raw: Path
        switch renderMode {
        case .asAuthored:
            raw = SVGPath.path(from: pathData)
        case .solidOuterContour:
            let subs = SVGPath.subpaths(from: pathData)
            raw = subs.max { lhs, rhs in
                let l = lhs.boundingRect
                let r = rhs.boundingRect
                return l.width * l.height < r.width * r.height
            } ?? SVGPath.path(from: pathData)
        }

        let scale = min(rect.width / nativeSize.width, rect.height / nativeSize.height)
        let scaledWidth = nativeSize.width * scale
        let scaledHeight = nativeSize.height * scale
        let dx = rect.minX + (rect.width - scaledWidth) / 2
        let dy = rect.minY + (rect.height - scaledHeight) / 2

        var transform = CGAffineTransform(scaleX: scale, y: scale)
        transform.tx = dx
        transform.ty = dy
        return raw.applying(transform)
    }
}

/// One icon cell: line/filled/thicker active states plus an optional notification dot.
struct LiquidIconView: View {
    let item: LiquidTabItem
    /// Live — true the instant this cell is hovered during a drag, or
    /// tapped. Drives only the bounce, so hovering still gives that
    /// tactile feedback without committing the icon's look yet.
    let isActive: Bool
    /// Committed — true only once this cell has actually been selected (a
    /// tap, or a drag's release), never during a drag's live hover. Drives
    /// the filled/outline artwork and the full-vs-dimmed opacity.
    let isVisuallySelected: Bool
    /// True only while a long-press-drag is live *and* this cell is its
    /// current target — distinct from `isActive`, which is also true for
    /// that same moment but doesn't say whether it's an in-progress hover
    /// versus an already-settled tap. While this is true the icon holds at
    /// its peak scale instead of auto-returning, since the user hasn't
    /// committed to this cell yet; it shrinks back the moment the hover
    /// moves elsewhere or the drag ends.
    var isDragHovering: Bool = false
    var tint: Color = .primary
    var size: CGFloat = 24
    /// Disabled once collapsed (matching the Pill's own hide-when-collapsed
    /// rule) — collapsed shows only the active tab, permanently active, so there's
    /// never a real "becomes active" transition to animate there anyway.
    var allowsPopAnimation: Bool = true
    /// True outside `.expanded` — a numbered badge shrinks to illegible at
    /// the compact/collapsed icon size, so those two states fall back to the
    /// same plain dot `hasNotification` already uses, and only the full
    /// `.expanded` bar shows the real count.
    var useCompactBadge: Bool = false

    /// Bumped once each time this cell is *tapped* (not hovered) while
    /// already inactive, replaying the one-shot pulse below from scratch.
    @State private var bounceTrigger = 0
    private var peakScale: CGFloat { 32 / size }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            iconBody
                .frame(width: size, height: size)
                .liquidBounce(trigger: bounceTrigger, peakScale: peakScale)
                .scaleEffect(isDragHovering ? peakScale : 1, anchor: .center)
                .animation(hoverAnimation, value: isDragHovering)

            if showsNumericBadge, let badgeCount = item.badgeCount {
                // Bigger than the plain dot and overlaps the corner more —
                // doesn't affect `cellSize`/layout since it's just an
                // offset ZStack overlay, same as the dot it replaces.
                LiquidBadgeView(count: badgeCount)
                    .liquidBounce(trigger: bounceTrigger, peakScale: peakScale, anchor: .bottomLeading)
                    .scaleEffect(isDragHovering ? peakScale : 1, anchor: .bottomLeading)
                    .animation(hoverAnimation, value: isDragHovering)
                    .offset(x: 9, y: -8)
                    .transition(indicatorTransition)
            } else if showsDot {
                Circle()
                    .fill(LiquidIconView.accent)
                    .frame(width: 7, height: 7)
                    .liquidBounce(trigger: bounceTrigger, peakScale: peakScale, anchor: .bottomLeading)
                    .scaleEffect(isDragHovering ? peakScale : 1, anchor: .bottomLeading)
                    .animation(hoverAnimation, value: isDragHovering)
                    .offset(x: 4, y: -4)
                    .transition(indicatorTransition)
            }
        }
        // Both indicators are plain inputs the host app clears once the user
        // has seen whatever they were flagging, so appearing and disappearing
        // is the *normal* case, not an edge case — animating it here means a
        // host can just flip `hasNotification`/`badgeCount` and get the scale-
        // down-and-vanish for free, without wrapping it in `withAnimation`.
        .animation(indicatorAnimation, value: showsNumericBadge)
        .animation(indicatorAnimation, value: showsDot)
        .animation(indicatorAnimation, value: item.badgeCount)
        .onChange(of: isActive) { _, newValue in
            // A drag's hover already handled by the `isDragHovering`-driven
            // scaleEffect above — only a genuine tap needs the one-shot
            // pulse, so this only fires for that case.
            guard newValue, allowsPopAnimation, !isDragHovering else { return }
            bounceTrigger += 1
        }
    }

    /// X's own notification blue, shared by the dot, the numbered badge, and
    /// the compose button's default accent.
    static let accent = Color(red: 29.0 / 255, green: 155.0 / 255, blue: 240.0 / 255)

    private var hoverAnimation: Animation {
        .easeInOut(duration: 0.15)
    }

    /// Scale-from-the-corner rather than the default centered scale, so the
    /// indicator collapses toward the icon it belongs to instead of shrinking
    /// into empty space beside it.
    private var indicatorTransition: AnyTransition {
        .scale(scale: 0.1, anchor: .bottomLeading).combined(with: .opacity)
    }

    private var indicatorAnimation: Animation {
        .spring(response: 0.35, dampingFraction: 0.7)
    }

    private var showsNumericBadge: Bool {
        !useCompactBadge && (item.badgeCount ?? 0) > 0
    }

    private var showsDot: Bool {
        useCompactBadge ? ((item.badgeCount ?? 0) > 0 || item.hasNotification) : item.hasNotification
    }

    @ViewBuilder
    private var iconBody: some View {
        if let avatarImage = item.avatarImage {
            avatarBody(avatarImage)
        } else {
            glyphBody
        }
    }

    /// A user photo fills the icon's frame as a circle. Since a photo has no
    /// filled/outline variant to signal selection with, the selected state is
    /// a ring drawn *outside* the image's own bounds (via `.overlay` on the
    /// clipped circle, stroked at half width so it reads as a hairline at
    /// this size) rather than any change to the photo itself.
    private func avatarBody(_ image: Image) -> some View {
        image
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay {
                Circle()
                    .strokeBorder(tint, lineWidth: isVisuallySelected ? 2 : 0)
            }
    }

    @ViewBuilder
    private var glyphBody: some View {
        if isVisuallySelected, let activePath = item.activePath {
            // Real dedicated artwork, once supplied — rendered as-is.
            LiquidIconShape(pathData: activePath, nativeSize: item.iconNativeSize)
                .fill(tint, style: FillStyle(eoFill: true))
        } else if isVisuallySelected, item.thickerActiveStroke {
            // Search: bold outline, not filled.
            let shape = LiquidIconShape(pathData: item.iconPath, nativeSize: item.iconNativeSize)
            shape
                .fill(tint, style: FillStyle(eoFill: true))
                .overlay(shape.stroke(tint, lineWidth: 1.5))
        } else if isVisuallySelected {
            // Solid filled glyph approximated from the outer contour only,
            // for icons with no dedicated `activePath` artwork.
            LiquidIconShape(pathData: item.iconPath, nativeSize: item.iconNativeSize, renderMode: .solidOuterContour)
                .fill(tint)
        } else {
            LiquidIconShape(pathData: item.iconPath, nativeSize: item.iconNativeSize)
                .fill(tint, style: FillStyle(eoFill: true))
        }
    }
}

/// A numbered notification badge — a circle for a single digit, widening
/// into a pill as the number grows. A bare `Capsule` naturally resolves to
/// a perfect circle when its frame is square, so no separate circle/pill
/// branching is needed: the text's own width (plus padding) drives the
/// shape, with `minWidth` just floors it at a circle for one digit.
private struct LiquidBadgeView: View {
    let count: Int
    private let height: CGFloat = 16

    var body: some View {
        Text("\(count)")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 4)
            .frame(minWidth: height, minHeight: height)
            .background {
                Capsule().fill(LiquidIconView.accent)
            }
            // Without this the pill visibly re-lays-out digit-by-digit as the
            // count changes; a numeric transition keeps it a single motion.
            .contentTransition(.numericText())
    }
}
