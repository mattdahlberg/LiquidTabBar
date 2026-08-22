import CoreGraphics

/// One entry in a `LiquidTabBar`.
public struct LiquidTabItem: Sendable {
    /// Line-icon SVG path data, rendered even-odd (gives the hollow "outline" look).
    public let iconPath: String

    /// The `d` path's source SVG viewBox size (defaults to the common 24x24).
    public var iconNativeSize: CGSize

    /// Optional dedicated artwork for the active state. When `nil`, active state is
    /// approximated from `iconPath` (nonzero fill, or a stroke boost for `thickerActiveStroke`).
    public var activePath: String?

    /// Shows a small notification dot in the icon's top-right corner. Mutually
    /// exclusive with `badgeCount` in practice — an item showing a numbered
    /// badge has no separate use for the plain dot.
    public var hasNotification: Bool

    /// Shows a numbered badge overlapping the icon's top-right corner instead
    /// of the plain dot — a circle for a single digit, widening into a pill
    /// for multiple digits. `nil` or `0` shows nothing.
    public var badgeCount: Int?

    /// Active state renders as a thicker outline instead of a filled glyph (e.g. Search).
    public var thickerActiveStroke: Bool

    public init(
        iconPath: String,
        iconNativeSize: CGSize = CGSize(width: 24, height: 24),
        activePath: String? = nil,
        hasNotification: Bool = false,
        badgeCount: Int? = nil,
        thickerActiveStroke: Bool = false
    ) {
        self.iconPath = iconPath
        self.iconNativeSize = iconNativeSize
        self.activePath = activePath
        self.hasNotification = hasNotification
        self.badgeCount = badgeCount
        self.thickerActiveStroke = thickerActiveStroke
    }
}
