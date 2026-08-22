//
//  NotificationsView.swift
//  MyXNav
//

import SwiftUI
import LiquidTabBar

struct NotificationsView: View {
    var body: some View {
        LiquidScrollView {
            LazyVStack(spacing: 0) {
                ForEach(0..<18, id: \.self) { index in
                    SkeletonRow(seed: index + 200)
                    FeedSeparator()
                }
            }
            .padding(.top, 24)
            .padding(.bottom, 140)
        }
    }
}

#Preview {
    NotificationsView()
        .background(Color.black)
        .preferredColorScheme(.dark)
}
