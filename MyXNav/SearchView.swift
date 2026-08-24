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
                // Raising the keyboard here is worth trying: the bar stays
                // pinned to the bottom edge and lets the keyboard cover it,
                // rather than riding up to sit on top of it.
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
