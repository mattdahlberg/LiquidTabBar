//
//  SkeletonRow.swift
//  MyXNav
//

import SwiftUI

/// A single wireframe/skeleton timeline row: avatar, text lines, and — for
/// posts with an image — a real photo (blurred, as a placeholder-style layer)
/// instead of a flat gray box, so the nav bar's frosted material has actual
/// color/vibrance to blur against.
struct SkeletonRow: View {
    var seed: Int
    var showImage: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Circle()
                    .fill(Color.gray.opacity(0.22))
                    .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        bar(width: 90, height: 12)
                        bar(width: 50, height: 12)
                    }
                    bar(width: 220, height: 10)
                    bar(width: 160, height: 10)
                }
            }

            if showImage {
                postImage
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var postImage: some View {
        AsyncImage(url: URL(string: "https://picsum.photos/seed/\(seed)/900/600")) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .scaledToFill()
                    .blur(radius: 7)
            default:
                Color.gray.opacity(0.18)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 150)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func bar(width: CGFloat, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: height / 2)
            .fill(Color.gray.opacity(0.2))
            .frame(width: width, height: height)
    }
}

/// A subtle, reliably-visible line between feed rows (plain `Divider()` can be
/// too faint against a pure black background).
struct FeedSeparator: View {
    var body: some View {
        Rectangle()
            .fill(Color.white.opacity(0.1))
            .frame(height: 0.5)
    }
}

#Preview {
    VStack(spacing: 0) {
        SkeletonRow(seed: 1, showImage: true)
        FeedSeparator()
        SkeletonRow(seed: 2)
    }
    .background(Color.black)
    .preferredColorScheme(.dark)
}
