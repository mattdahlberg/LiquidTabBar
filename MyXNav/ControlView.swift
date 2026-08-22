//
//  ControlView.swift
//  MyXNav
//

import SwiftUI
import LiquidTabBar

/// Coordinates tab selection and hosts the floating `LiquidTabBar` over the
/// active tab's scrollable content.
struct ControlView: View {
    @StateObject private var navCoordinator = LiquidScrollCoordinator()
    @State private var navState: LiquidNavState = .expanded
    @State private var selectedTab = 0

    private let glass: Glass = .regular

    private let tabs: [LiquidTabItem] = [
        LiquidTabItem(iconPath: LiquidTabIcons.home, hasNotification: true),
        LiquidTabItem(iconPath: LiquidTabIcons.search, thickerActiveStroke: true),
        LiquidTabItem(
            iconPath: LiquidTabIcons.notification,
            activePath: LiquidTabIcons.notificationFilled,
            hasNotification: true
        ),
        LiquidTabItem(iconPath: LiquidTabIcons.chat, hasNotification: true),
        LiquidTabItem(
            iconPath: LiquidTabIcons.accountOutlined,
            iconNativeSize: LiquidTabIcons.accountNativeSize,
            activePath: LiquidTabIcons.accountFilled
        )
    ]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            switch selectedTab {
            case 0: HomeFeedView()
            case 1: SearchView()
            case 2: NotificationsView()
            case 3: ChatView()
            default: AccountView()
            }
        }
        .preferredColorScheme(.dark)
        .liquidTabBar(
            selection: $selectedTab,
            items: tabs,
            coordinator: navCoordinator,
            navState: navState,
            glass: glass,
            showCompose: selectedTab == 0
        ) {
            // Compose/post action — wire up when the mockup defines the flow.
        }
        .onAppear {
            navCoordinator.onStateChange = { newState in
                navState = newState
            }
        }
    }
}

#Preview {
    ControlView()
}
