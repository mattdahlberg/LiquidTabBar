//
//  SearchView.swift
//  MyXNav
//

import SwiftUI
import LiquidTabBar

struct SearchView: View {
    var body: some View {
        LiquidScrollView {
            LazyVStack(spacing: 0) {
                ForEach(0..<20, id: \.self) { index in
                    SkeletonRow(seed: index + 100, showImage: index % 4 == 0)
                    FeedSeparator()
                }
            }
            .padding(.top, 24)
            .padding(.bottom, 140)
        }
    }
}

#Preview {
    SearchView()
        .background(Color.black)
        .preferredColorScheme(.dark)
}
