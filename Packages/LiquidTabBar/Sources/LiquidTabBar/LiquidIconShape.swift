import SwiftUI

extension View {
    /// The 24->32->24-style one-shot pulse, factored out so the icon glyph
    /// and its badge/dot can share identical timing while each scales
    /// around its own anchor rather than the ZStack's combined center.
    func liquidBounce(trigger: Int, peakScale: CGFloat, anchor: UnitPoint = .center) -> some View {
        phaseAnimator([false, true, false], trigger: trigger) { content, phase in
            content.scaleEffect(phase ? peakScale : 1, anchor: anchor)
        } animation: { phase in
            phase ? .easeOut(duration: 0.175) : .easeIn(duration: 0.175)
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
    var tint: Color = .primary
    var size: CGFloat = 24
    /// Disabled once collapsed (matching the Pill's own hide-when-collapsed
    /// rule) — collapsed shows only Home, permanently active, so there's
    /// never a real "becomes active" transition to animate there anyway.
    var allowsPopAnimation: Bool = true

    /// Bumped once each time this cell newly becomes active (by tap *or* by
    /// a drag hovering onto it), replaying the bounce below from scratch.
    @State private var bounceTrigger = 0

    var body: some View {
        ZStack(alignment: .topTrailing) {
            iconBody
                .frame(width: size, height: size)
                .liquidBounce(trigger: bounceTrigger, peakScale: 32 / size)

            if let badgeCount = item.badgeCount, badgeCount > 0 {
                // Bigger than the plain dot and overlaps the corner more —
                // doesn't affect `cellSize`/layout since it's just an
                // offset ZStack overlay, same as the dot it replaces.
                LiquidBadgeView(count: badgeCount)
                    .liquidBounce(trigger: bounceTrigger, peakScale: 32 / size, anchor: .bottomLeading)
                    .offset(x: 9, y: -8)
            } else if item.hasNotification {
                Circle()
                    .fill(Color(red: 29.0 / 255, green: 155.0 / 255, blue: 240.0 / 255))
                    .frame(width: 7, height: 7)
                    .liquidBounce(trigger: bounceTrigger, peakScale: 32 / size, anchor: .bottomLeading)
                    .offset(x: 4, y: -4)
            }
        }
        .onChange(of: isActive) { _, newValue in
            guard newValue, allowsPopAnimation else { return }
            bounceTrigger += 1
        }
    }

    // TEST: selected icon at full opacity, others dimmed to 70%.
    private var effectiveTint: Color {
        tint.opacity(isVisuallySelected ? 1.0 : 0.7)
    }

    @ViewBuilder
    private var iconBody: some View {
        if isVisuallySelected, let activePath = item.activePath {
            // Real dedicated artwork, once supplied — rendered as-is.
            LiquidIconShape(pathData: activePath, nativeSize: item.iconNativeSize)
                .fill(effectiveTint, style: FillStyle(eoFill: true))
        } else if isVisuallySelected, item.thickerActiveStroke {
            // Search: bold outline, not filled.
            let shape = LiquidIconShape(pathData: item.iconPath, nativeSize: item.iconNativeSize)
            shape
                .fill(effectiveTint, style: FillStyle(eoFill: true))
                .overlay(shape.stroke(effectiveTint, lineWidth: 1.5))
        } else if isVisuallySelected {
            // Solid filled glyph approximated from the outer contour only,
            // for icons with no dedicated `activePath` artwork.
            LiquidIconShape(pathData: item.iconPath, nativeSize: item.iconNativeSize, renderMode: .solidOuterContour)
                .fill(effectiveTint)
        } else {
            LiquidIconShape(pathData: item.iconPath, nativeSize: item.iconNativeSize)
                .fill(effectiveTint, style: FillStyle(eoFill: true))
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
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 4)
            .frame(minWidth: height, minHeight: height)
            .background {
                Capsule().fill(Color(red: 29.0 / 255, green: 155.0 / 255, blue: 240.0 / 255))
            }
    }
}
