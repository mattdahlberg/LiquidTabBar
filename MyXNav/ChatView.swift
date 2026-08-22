//
//  ChatView.swift
//  MyXNav
//

import SwiftUI
import LiquidTabBar

struct ChatView: View {
    var body: some View {
        LiquidScrollView {
            LazyVStack(spacing: 0) {
                ForEach(0..<18, id: \.self) { index in
                    SkeletonRow(seed: index + 300)
                    FeedSeparator()
                }
            }
            .padding(.top, 24)
            .padding(.bottom, 140)
        }
    }
}

#Preview {
    ChatView()
        .background(Color.black)
        .preferredColorScheme(.dark)
}
