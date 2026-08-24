//
//  SearchView.swift
//  MyXNav
//

import SwiftUI
import LiquidTabBar

struct SearchView: View {
    @State private var query = ""

    var body: some View {
        LiquidScrollView {
            LazyVStack(spacing: 0) {
                // Present mainly so the bar's keyboard behavior is testable:
                // tapping in here raises the keyboard, and the bar should stay
                // pinned at the bottom edge and let the keyboard cover it
                // rather than riding up on top of it.
                TextField("Search", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)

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
