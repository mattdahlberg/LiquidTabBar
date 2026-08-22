# MyXNav

A custom floating tab bar for SwiftUI, modeled on X's navigation: vector icons rendered
straight from SVG path data, a scroll-reactive bar that shrinks and then collapses down
to just Home as you scroll, and a separate floating compose button. Built as a standalone
Swift Package (`LiquidTabBar`) with a demo app on top showing it over a skeleton/wireframe
timeline feed.

It intentionally uses a hand-built blurred/tinted material rather than the stock system
Liquid Glass API, so the look is fully custom and tweakable.

## Requirements

- iOS 26+
- Xcode 26+

## Usage

```swift
import LiquidTabBar

struct RootView: View {
    @State private var selectedTab = 0

    private let tabs: [LiquidTabItem] = [
        LiquidTabItem(iconPath: LiquidTabIcons.home, hasNotification: true),
        LiquidTabItem(iconPath: LiquidTabIcons.search, thickerActiveStroke: true),
        LiquidTabItem(iconPath: LiquidTabIcons.notification, hasNotification: true),
        LiquidTabItem(iconPath: LiquidTabIcons.chat, hasNotification: true)
    ]

    var body: some View {
        MyContent()
            .liquidTabBar(selection: $selectedTab, items: tabs) {
                // compose/post action
            }
    }
}
```

Wrap any scrollable content in `LiquidScrollView` (a drop-in `ScrollView` replacement) so
the bar knows when to shrink, collapse, or restore:

```swift
LiquidScrollView {
    LazyVStack { /* your rows */ }
}
```

## Running the demo

Open `MyXNav.xcodeproj` in Xcode and run the `MyXNav` scheme on an iOS 26+ simulator or device.

## Status

Icon active-states (filled Home/Notifications/Chat, bold-weight Search) and exact bar/dot
colors are placeholders pending final mockup artwork — see `LiquidTabItem.activePath` to
drop in real assets once ready.

## License

MIT — see [LICENSE](LICENSE).
