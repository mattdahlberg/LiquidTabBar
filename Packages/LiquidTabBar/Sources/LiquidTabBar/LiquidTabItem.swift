import SwiftUI

/// One entry in a `LiquidTabBar`.
///
/// Items carry only what the *bar* needs to draw a tab — artwork plus its
/// unread indicators. They deliberately don't know anything about which view
/// a tab shows or how the bar behaves on that view; both of those are the
/// adopting app's to decide (see ``LiquidTabBarBehavior``).
///
/// ```swift
/// LiquidTabItem(iconPath: LiquidTabIcons.home, hasNotification: hasNewPosts)
/// LiquidTabItem(iconPath: LiquidTabIcons.chat, badgeCount: unreadMessages)
/// LiquidTabItem(iconPath: LiquidTabIcons.accountOutlined, avatarImage: userPhoto)
/// ```
public struct LiquidTabItem: Sendable {
    /// Line-icon SVG path data, rendered even-odd (gives the hollow "outline" look).
    ///
    /// Still required even when ``avatarImage`` is set — it's the fallback the
    /// tab falls back to whenever no photo is available (signed out, still
    /// loading, load failed), so the bar never renders an empty cell.
    public let iconPath: String

    /// The `d` path's source SVG viewBox size (defaults to the common 24x24).
    public var iconNativeSize: CGSize

    /// Optional dedicated artwork for the active state. When `nil`, active state is
    /// approximated from `iconPath` (nonzero fill, or a stroke boost for `thickerActiveStroke`).
    public var activePath: String?

    /// A user photo to render in place of the glyph — circular, filling the
    /// icon's frame, with a ring around it while the tab is selected (a photo
    /// has no filled/outline variant to distinguish selection with).
    ///
    /// Nothing in this package fetches, caches, or picks the image; supplying
    /// one is entirely the adopting app's job. Anything `Image` can express
    /// works — `Image(uiImage:)` for a downloaded or photo-picker result,
    /// `Image("asset")`, `Image(systemName:)`. Leave `nil` and the tab renders
    /// ``iconPath`` exactly as any other tab does.
    ///
    /// ```swift
    /// LiquidTabItem(
    ///     iconPath: LiquidTabIcons.accountOutlined,
    ///     activePath: LiquidTabIcons.accountFilled,
    ///     avatarImage: profile.photo.map(Image.init(uiImage:))
    /// )
    /// ```
    public var avatarImage: Image?

    /// Shows a small notification dot in the icon's top-right corner —
    /// "there's something new here" without a count, the way a timeline
    /// signals unseen posts.
    ///
    /// This is a plain input, not state the bar owns: drive it from your own
    /// model and set it back to `false` once the user has seen the new
    /// content. It animates in and out on its own whenever the value changes.
    ///
    /// Mutually exclusive with ``badgeCount`` in practice — an item showing a
    /// numbered badge has no separate use for the plain dot.
    public var hasNotification: Bool

    /// Shows a numbered badge overlapping the icon's top-right corner instead
    /// of the plain dot — a circle for a single digit, widening into a pill
    /// for multiple digits. `nil` or `0` shows nothing.
    ///
    /// Like ``hasNotification``, this is a plain input that animates itself in
    /// and out; clear it once the user has read whatever it was counting.
    public var badgeCount: Int?

    /// Active state renders as a thicker outline instead of a filled glyph (e.g. Search).
    public var thickerActiveStroke: Bool

    public init(
        iconPath: String,
        iconNativeSize: CGSize = CGSize(width: 24, height: 24),
        activePath: String? = nil,
        avatarImage: Image? = nil,
        hasNotification: Bool = false,
        badgeCount: Int? = nil,
        thickerActiveStroke: Bool = false
    ) {
        self.iconPath = iconPath
        self.iconNativeSize = iconNativeSize
        self.activePath = activePath
        self.avatarImage = avatarImage
        self.hasNotification = hasNotification
        self.badgeCount = badgeCount
        self.thickerActiveStroke = thickerActiveStroke
    }
}
