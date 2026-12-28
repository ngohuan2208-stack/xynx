import SwiftUI

struct XynxBannerHeader: View {
    let imageName: String
    let badge: String
    let badgeColor: Color
    let secondaryBadge: String?
    let title: String
    let subtitle: String
    var height: CGFloat = 172

    init(
        imageName: String,
        badge: String,
        badgeColor: Color = .xynxAccent,
        secondaryBadge: String? = nil,
        title: String,
        subtitle: String,
        height: CGFloat = 172
    ) {
        self.imageName = imageName
        self.badge = badge
        self.badgeColor = badgeColor
        self.secondaryBadge = secondaryBadge
        self.title = title
        self.subtitle = subtitle
        self.height = height
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Image(imageName)
                .resizable()
                .scaledToFill()
                .frame(height: height)
                .clipped()
                .overlay(
                    LinearGradient(
                        colors: [.black.opacity(0.12), .black.opacity(0.55), .black.opacity(0.84)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 8) {
                    XynxBadgePill(text: badge, color: badgeColor)
                    if let secondaryBadge {
                        XynxBadgePill(text: secondaryBadge, color: .white, solidBackground: Color.white.opacity(0.14))
                    }
                }

                Text(title)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)

                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(2)
            }
            .padding(18)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.18), .white.opacity(0.04)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: .black.opacity(0.35), radius: 14, y: 8)
    }
}

struct XynxBadgePill: View {
    let text: String
    let color: Color
    var solidBackground: Color? = nil

    var body: some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .tracking(0.3)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(solidBackground ?? color.opacity(0.2))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }
}

struct XynxGlassCard<Content: View>: View {
    var cornerRadius: CGFloat = 20
    var strokeColor: Color = .white.opacity(0.08)
    var padding: CGFloat = 16
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .background(
                ZStack {
                    Color.xynxCard
                    LinearGradient(
                        colors: [.white.opacity(0.04), .clear],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(strokeColor, lineWidth: 1)
            )
    }
}

struct XynxMetricTile: View {
    let title: String
    let value: String
    var accent: Color = .white

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
    }
}
