import SwiftUI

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
    let isActive: Bool
    var tint: Color = .primary
    var size: CGFloat = 24

    var body: some View {
        ZStack(alignment: .topTrailing) {
            iconBody
                .frame(width: size, height: size)

            if item.hasNotification {
                Circle()
                    .fill(Color(red: 0.31, green: 0.71, blue: 1.0))
                    .frame(width: 7, height: 7)
                    .offset(x: 4, y: -4)
            }
        }
    }

    @ViewBuilder
    private var iconBody: some View {
        if isActive, let activePath = item.activePath {
            // Real dedicated artwork, once supplied — rendered as-is.
            LiquidIconShape(pathData: activePath, nativeSize: item.iconNativeSize)
                .fill(tint, style: FillStyle(eoFill: true))
        } else if isActive, item.thickerActiveStroke {
            // Search: bold outline, not filled.
            let shape = LiquidIconShape(pathData: item.iconPath, nativeSize: item.iconNativeSize)
            shape
                .fill(tint, style: FillStyle(eoFill: true))
                .overlay(shape.stroke(tint, lineWidth: 1.5))
        } else if isActive {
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
