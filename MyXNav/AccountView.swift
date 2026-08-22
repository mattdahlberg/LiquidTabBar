//
//  AccountView.swift
//  MyXNav
//

import SwiftUI
import LiquidTabBar

struct AccountView: View {
    var body: some View {
        LiquidScrollView {
            LazyVStack(spacing: 0) {
                ForEach(0..<18, id: \.self) { index in
                    SkeletonRow(seed: index + 400, showImage: index % 5 == 0)
                    FeedSeparator()
                }
            }
            .padding(.top, 24)
            .padding(.bottom, 140)
        }
    }
}

#Preview {
    AccountView()
        .background(Color.black)
        .preferredColorScheme(.dark)
}
