import SwiftUI

struct DashboardCard<Content: View, Trailing: View>: View {
    var title: String
    var subtitle: String?
    var symbol: String
    var accent: Color
    var trailing: Trailing
    @ViewBuilder var content: Content

    init(
        title: String,
        subtitle: String? = nil,
        symbol: String,
        accent: Color,
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self.accent = accent
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(accent.opacity(0.14))
                    Image(systemName: symbol)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(accent)
                }
                .frame(width: 26, height: 26)

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .sectionLabel()
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.label(10.5))
                            .foregroundStyle(Ink.textTertiary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)
                trailing
            }

            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

extension DashboardCard where Trailing == EmptyView {
    init(
        title: String,
        subtitle: String? = nil,
        symbol: String,
        accent: Color,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            title: title,
            subtitle: subtitle,
            symbol: symbol,
            accent: accent,
            trailing: { EmptyView() },
            content: content
        )
    }
}

struct InfoRow: View {
    var label: String
    var value: String
    var valueColor: Color = Ink.textPrimary
    var monospaced = false

    var body: some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.label(11.5))
                .foregroundStyle(Ink.textSecondary)
            Spacer(minLength: 8)
            Text(value)
                .font(monospaced ? .system(size: 11.5, weight: .medium).monospacedDigit() : .label(11.5, weight: .medium))
                .foregroundStyle(valueColor)
                .lineLimit(1)
        }
    }
}

struct LegendDot: View {
    var color: Color
    var label: String
    var value: String?

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 5, height: 5)
            Text(label)
                .font(.label(10.5))
                .foregroundStyle(Ink.textTertiary)
            if let value {
                Text(value)
                    .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Ink.textSecondary)
            }
        }
    }
}

struct VerticalDivider: View {
    var body: some View {
        Rectangle()
            .fill(Ink.stroke)
            .frame(width: 1)
            .padding(.vertical, 6)
    }
}

/// 卡片右上角的“明细 / 收起”胶囊按钮。
struct DetailToggleButton: View {
    var title: String
    var isExpanded: Bool
    var accent: Color
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Text(isExpanded ? "收起" : title)
                    .lineLimit(1)
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 7.5, weight: .bold))
            }
            .font(.label(9.5, weight: .semibold))
            .fixedSize()
            .foregroundStyle(accent)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(
                Capsule(style: .continuous)
                    .fill(accent.opacity(0.12))
            )
        }
        .buttonStyle(.plain)
        .help(isExpanded ? "收起明细" : "查看各应用明细")
        .accessibilityLabel(isExpanded ? "收起明细" : "查看明细")
    }
}

struct MetricHero: View {
    var label: String
    var value: String
    var detail: String
    var values: [Double]
    var color: Color
    var fixedMax: Double?
    var fraction: Double? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Text(label)
                    .sectionLabel()
                Spacer()
                Text(detail)
                    .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(Ink.textTertiary)
                    .lineLimit(1)
            }

            Text(value)
                .font(.metric(30))
                .foregroundStyle(Ink.textPrimary)
                .padding(.top, 7)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            if let fraction {
                UsageBar(value: fraction, color: color, height: 4)
                    .padding(.top, 8)
            } else {
                Sparkline(values: values, color: color, fixedMax: fixedMax)
                    .frame(height: 24)
                    .padding(.top, 10)
            }
        }
    }
}
