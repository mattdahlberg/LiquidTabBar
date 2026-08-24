# LiquidTabBar

![A floating Liquid Glass tab bar over a dark feed, with Home selected, unread badges on the
Notifications and Chat tabs, and a blue compose button above it](docs/media/LiquidTabBar.png)

A floating tab bar for SwiftUI, modeled on X's navigation and built on Apple's real system
Liquid Glass material (`.glassEffect`). Vector icons render straight from SVG path data, so
you can drop in your own artwork without shipping image assets.

Three scroll behaviors, chosen per view. Nothing is inferred from a tab's index, icon, or
view — you pick what each screen does.

The point is that navigation doesn't have to be the stock `TabView`. Look, feel, and
interaction are all yours to design — this is one worked example of doing that on iOS 26.

Built as a standalone Swift Package (`LiquidTabBar`) with a demo app on top showing it over
a skeleton/wireframe timeline feed.

## Requirements

- iOS 26+
- Xcode 26+

## Installation

Add the package to your project, then `import LiquidTabBar`.

## Usage

The minimum adoption is one modifier, and it opts you into nothing:

```swift
import LiquidTabBar

struct RootView: View {
    @State private var selectedTab = 0

    private let tabs: [LiquidTabItem] = [
        LiquidTabItem(iconPath: LiquidTabIcons.home),
        LiquidTabItem(iconPath: LiquidTabIcons.search, thickerActiveStroke: true),
        LiquidTabItem(iconPath: LiquidTabIcons.notification),
        LiquidTabItem(iconPath: LiquidTabIcons.chat)
    ]

    var body: some View {
        MyContent()
            .liquidTabBar(selection: $selectedTab, items: tabs)
    }
}
```

That gives you a `.static` bar — it renders, it responds to taps, and it never moves on its
own. Everything past that is opt-in.

## Every combination

Only two things ever change between one bar and another:

1. **`behavior:`** — how it reacts to scrolling (`.static`, `.collapsible`, `.hideable`)
2. **`onCompose:`** — include this line to get the floating compose button, leave it out for no button

Everything else stays exactly as written above. Six combinations in total:

| | Code | Preview |
| --- | --- | --- |
| **Static**<br>Never moves | <pre>.liquidTabBar(<br>&nbsp;&nbsp;selection: $selectedTab,<br>&nbsp;&nbsp;items: tabs<br>)</pre> | <img src="docs/media/static.gif" width="240" alt="Static tab bar"> |
| **Static + compose** | <pre>.liquidTabBar(<br>&nbsp;&nbsp;selection: $selectedTab,<br>&nbsp;&nbsp;items: tabs,<br>&nbsp;&nbsp;onCompose: { compose() }<br>)</pre> | <img src="docs/media/static-compose.gif" width="240" alt="Static tab bar with compose button"> |
| **Collapsible**<br>Shrinks, then collapses to one icon | <pre>.liquidTabBar(<br>&nbsp;&nbsp;selection: $selectedTab,<br>&nbsp;&nbsp;items: tabs,<br>&nbsp;&nbsp;behavior: .collapsible<br>)</pre> | <img src="docs/media/collapsible.gif" width="240" alt="Collapsible tab bar"> |
| **Collapsible + compose** | <pre>.liquidTabBar(<br>&nbsp;&nbsp;selection: $selectedTab,<br>&nbsp;&nbsp;items: tabs,<br>&nbsp;&nbsp;behavior: .collapsible,<br>&nbsp;&nbsp;onCompose: { compose() }<br>)</pre> | <img src="docs/media/collapsible-compose.gif" width="240" alt="Collapsible tab bar with compose button"> |
| **Hideable**<br>Shrinks, then slides away | <pre>.liquidTabBar(<br>&nbsp;&nbsp;selection: $selectedTab,<br>&nbsp;&nbsp;items: tabs,<br>&nbsp;&nbsp;behavior: .hideable<br>)</pre> | <img src="docs/media/hideable.gif" width="240" alt="Hideable tab bar"> |
| **Hideable + compose** | <pre>.liquidTabBar(<br>&nbsp;&nbsp;selection: $selectedTab,<br>&nbsp;&nbsp;items: tabs,<br>&nbsp;&nbsp;behavior: .hideable,<br>&nbsp;&nbsp;onCompose: { compose() }<br>)</pre> | <img src="docs/media/hideable-compose.gif" width="240" alt="Hideable tab bar with compose button"> |

The two scroll-reactive behaviors need your content to report its scroll position — see
[Reporting scroll](#reporting-scroll) below. `.static` works with any content.

## Behaviors

Pass `behavior:` to change how the bar reacts to scrolling. It defaults to `.static`, so
adding the modifier to a view never silently opts it into motion you didn't ask for.

| Behavior | What it does |
| --- | --- |
| `.static` | Never reacts to scrolling. The default. |
| `.collapsible` | Shrinks as you scroll down — full size → slightly scaled → collapsed to just the active tab's icon in the corner. Tapping that icon expands it again. |
| `.hideable` | Shrinks, then slides the whole bar off the bottom of the screen. Scrolling up brings it back. |

```swift
MyFeed()
    .liquidTabBar(selection: $selectedTab, items: tabs, behavior: .collapsible)
```

Different screens can each pass whatever suits them — the bar resets itself to its resting
state whenever `selection` or `behavior` changes, so state from one screen never leaks onto
the next.

### Reporting scroll

The scroll-reactive behaviors need your content to report its scroll offset. Use
`LiquidScrollView`, a drop-in `ScrollView` replacement, anywhere inside the view:

```swift
LiquidScrollView {
    LazyVStack { /* your rows */ }
}
```

`.static` works with any content at all.

### Keyboard

The bar stays pinned to the bottom edge when a keyboard appears, and the keyboard covers it —
matching `TabView`/`UITabBar`, and applying to every behavior. It won't ride up and sit on top
of the keyboard, which is what SwiftUI's default keyboard avoidance would otherwise do to a
bottom-aligned overlay.

## Compose button

Pass an `onCompose` action to get the floating compose button. Omit it and there's no
button — so, like behavior, you get nothing you didn't ask for:

```swift
MyFeed()
    .liquidTabBar(selection: $selectedTab, items: tabs, behavior: .hideable) {
        showComposer = true
    }
```

To keep the same action wired up but hide the button on certain screens, pass
`showsCompose:`:

```swift
.liquidTabBar(
    selection: $selectedTab,
    items: tabs,
    showsCompose: selectedTab == 0,
    onCompose: { showComposer = true }
)
```

## Unread indicators

`LiquidTabItem` draws two kinds of unread indicator, both of which animate themselves in and
out when the value changes — no `withAnimation` needed on your side:

```swift
// A plain dot: "there's something new here", no count.
LiquidTabItem(iconPath: LiquidTabIcons.home, hasNotification: hasUnseenPosts)

// A numbered badge — a circle for one digit, widening into a pill beyond that.
LiquidTabItem(iconPath: LiquidTabIcons.chat, badgeCount: unreadMessages)
```

These are plain inputs, not state the bar owns. Drive them from your own model and clear
them once the user has seen the content — the way a timeline dot disappears once you've
looked at the new posts. The demo app's `ControlView.markActiveTabSeen()` shows the shape of
that.

## Custom icons and avatars

`LiquidTabIcons` ships the demo set, but `iconPath` takes any SVG path data:

```swift
LiquidTabItem(
    iconPath: "M12 2 L22 22 L2 22 Z",
    iconNativeSize: CGSize(width: 24, height: 24)
)
```

Selected state is approximated from the outline automatically. Supply `activePath` for real
filled artwork, or `thickerActiveStroke: true` to bolden the outline instead (the way Search
does).

An account tab can render the signed-in user's photo instead of a glyph — circular, with a
ring while selected. The `iconPath` you pass stays the fallback for signed-out, loading, and
failure states, so the tab is never empty:

```swift
LiquidTabItem(
    iconPath: LiquidTabIcons.accountOutlined,
    iconNativeSize: LiquidTabIcons.accountNativeSize,
    activePath: LiquidTabIcons.accountFilled,
    avatarImage: profile.photo.map(Image.init(uiImage:))
)
```

Nothing in the package fetches, caches, or picks that image — that's yours to supply.

## Appearance

```swift
.liquidTabBar(
    selection: $selectedTab,
    items: tabs,
    tint: .white,
    glass: .regular.tint(Color.black.opacity(0.35))
)
```

Keeping some tint on the glass is usually worth it: plain `.regular` is fully
backdrop-adaptive, and over bright content it can shift enough to wash out light icons.

## Running the demo

Open `MyXNav.xcodeproj` in Xcode and run the `MyXNav` scheme on an iOS 26+ simulator or
device. The demo wires its five tabs to different behaviors and compose-button settings, so
all three behaviors are reachable in one run.

## License

MIT — see [LICENSE](LICENSE).
