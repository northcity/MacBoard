import SwiftUI

extension ProviderKind {
    var color: Color {
        switch self {
        case .deepseek: return Accent.blue
        case .volcengine: return Color.adaptive(light: 0xD9531E, dark: 0xFF8A5B)
        case .aliyun: return Accent.violet
        }
    }

    var shortHint: String {
        switch self {
        case .deepseek: return "API Key"
        case .volcengine: return "AccessKey / SecretKey"
        case .aliyun: return "AccessKey / SecretKey"
        }
    }
}

struct QuotaSection: View {
    var quota: QuotaCenter
    var settings: AppSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text("API 额度")
                    .sectionLabel()
                Text("只读查询 · 凭据保存在钥匙串")
                    .font(.label(10))
                    .foregroundStyle(Ink.textTertiary)

                Spacer()

                if quota.states.values.contains(where: \.isLoading) {
                    ProgressView()
                        .controlSize(.mini)
                }

                Button {
                    quota.refreshAll()
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                        .font(.label(10.5, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Ink.textSecondary)
                .help("刷新所有 API 额度")
            }
            .padding(.horizontal, 2)

            HStack(alignment: .top, spacing: 14) {
                ForEach(ProviderKind.allCases) { kind in
                    ProviderQuotaCard(
                        kind: kind,
                        state: quota.states[kind] ?? .unconfigured,
                        quota: quota
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(height: 212)
        }
    }
}

struct ProviderQuotaCard: View {
    var kind: ProviderKind
    var state: QuotaState
    var quota: QuotaCenter

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            switch state {
            case .unconfigured:
                unconfiguredContent
            case .loading:
                loadingContent
            case .failed(let message):
                failedContent(message)
            case .loaded(let snapshot):
                loadedContent(snapshot)
            }
        }
        .padding(17)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .cardSurface()
    }

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(kind.color.opacity(0.14))
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(kind.color.opacity(0.18), lineWidth: 1)
                Image(systemName: kind.symbolName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(kind.color)
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 1) {
                Text(kind.displayName)
                    .font(.label(12.5, weight: .semibold))
                    .foregroundStyle(Ink.textPrimary)
                Text(kind.platformName)
                    .font(.label(9.5))
                    .foregroundStyle(Ink.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)
            statusIndicator
        }
    }

    @ViewBuilder
    private var statusIndicator: some View {
        switch state {
        case .loading:
            ProgressView()
                .controlSize(.mini)
        case .failed:
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 10))
                .foregroundStyle(Accent.rose)
        case .loaded:
            Circle()
                .fill(Accent.mint)
                .frame(width: 5, height: 5)
                .shadow(color: Accent.mint.opacity(0.6), radius: 3)
        case .unconfigured:
            Circle()
                .strokeBorder(Ink.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                .frame(width: 7, height: 7)
        }
    }

    private var unconfiguredContent: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("未配置")
                .font(.metric(24))
                .foregroundStyle(Ink.textTertiary)

            Text("填写 \(kind.shortHint)，即可自动查询额度。")
                .font(.label(10))
                .foregroundStyle(Ink.textTertiary)
                .lineLimit(2)

            VStack(spacing: 5) {
                ForEach(placeholderDetails, id: \.self) { label in
                    HStack {
                        Text(label)
                            .font(.label(10))
                            .foregroundStyle(Ink.textTertiary)
                        Spacer()
                        Text("—")
                            .font(.system(size: 10).monospacedDigit())
                            .foregroundStyle(Ink.textTertiary)
                    }
                }
            }

            Spacer(minLength: 0)

            SettingsLink {
                Text("去配置")
                    .font(.label(10.5, weight: .semibold))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .overlay(alignment: .bottomTrailing) {
            Image(systemName: kind.symbolName)
                .font(.system(size: 58, weight: .semibold))
                .foregroundStyle(kind.color.opacity(0.055))
                .padding(.trailing, 2)
                .padding(.bottom, 2)
                .allowsHitTesting(false)
        }
    }

    private var placeholderDetails: [String] {
        switch kind {
        case .deepseek: return ["账户总余额", "赠送余额", "充值余额"]
        case .volcengine: return ["账户可用余额", "现金余额", "信控额度"]
        case .aliyun: return ["账户可用额度", "现金余额", "信控额度"]
        }
    }

    private var loadingContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("正在查询…")
                .font(.metric(24))
                .foregroundStyle(Ink.textTertiary)

            RoundedRectangle(cornerRadius: 4)
                .fill(Ink.stroke)
                .frame(height: 10)
            RoundedRectangle(cornerRadius: 4)
                .fill(Ink.stroke)
                .frame(width: 120, height: 10)

            Spacer(minLength: 0)
        }
    }

    private func failedContent(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("查询失败")
                .font(.metric(22))
                .foregroundStyle(Accent.rose)
            Text(message)
                .font(.label(10.5))
                .foregroundStyle(Ink.textSecondary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                Button {
                    quota.refresh(kind)
                } label: {
                    Text("重试")
                        .font(.label(10.5, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                SettingsLink {
                    Text("检查配置")
                        .font(.label(10.5, weight: .semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Ink.textTertiary)
            }
        }
    }

    private func loadedContent(_ snapshot: QuotaSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(snapshot.headlineLabel)
                .font(.label(9.5))
                .foregroundStyle(Ink.textTertiary)

            Text(snapshot.headline)
                .font(.metric(27))
                .foregroundStyle(Ink.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.65)

            VStack(spacing: 5) {
                ForEach(snapshot.details.prefix(3)) { detail in
                    HStack {
                        Text(detail.label)
                            .font(.label(10))
                            .foregroundStyle(Ink.textTertiary)
                        Spacer()
                        Text(detail.value)
                            .font(.system(size: 10, weight: .medium).monospacedDigit())
                            .foregroundStyle(Ink.textSecondary)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.top, 2)

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                if let note = snapshot.note {
                    Text(note)
                        .font(.label(9.5))
                        .foregroundStyle(Ink.textTertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(Format.relative(snapshot.fetchedAt))
                    .font(.label(9.5))
                    .foregroundStyle(Ink.textTertiary)
                Button {
                    quota.refresh(kind)
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Ink.textTertiary)
                }
                .buttonStyle(.plain)
                .help("刷新 \(kind.displayName)")
            }
        }
    }
}
