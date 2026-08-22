//
//  HomeFeedView.swift
//  MyXNav
//

import SwiftUI
import LiquidTabBar

struct HomeFeedView: View {
    var body: some View {
        LiquidScrollView {
            LazyVStack(spacing: 0) {
                ForEach(0..<30, id: \.self) { index in
                    SkeletonRow(seed: index, showImage: index % 3 == 0)
                    FeedSeparator()
                }
            }
            .padding(.top, 24)
            .padding(.bottom, 140)
        }
    }
}

#Preview {
    HomeFeedView()
        .background(Color.black)
        .preferredColorScheme(.dark)
}
