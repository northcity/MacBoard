import AppKit
import SwiftUI

enum Ink {
    static let background = Color.adaptive(light: 0xF2F1EA, dark: 0x080B10)
    static let surface = Color.adaptive(light: 0xFFFFFF, dark: 0x10141C)
    static let surfaceRaised = Color.adaptive(light: 0xFBFBF7, dark: 0x161B26)
    static let stroke = Color.adaptive(light: 0x14181F, dark: 0xFFFFFF, lightAlpha: 0.09, darkAlpha: 0.08)
    static let strokeStrong = Color.adaptive(light: 0x14181F, dark: 0xFFFFFF, lightAlpha: 0.16, darkAlpha: 0.14)
    static let textPrimary = Color.adaptive(light: 0x15181E, dark: 0xF2F5FA)
    static let textSecondary = Color.adaptive(light: 0x5B6470, dark: 0x9AA5B5)
    static let textTertiary = Color.adaptive(light: 0x6B7480, dark: 0x7A8596)
    static let grid = Color.adaptive(light: 0x14181F, dark: 0xFFFFFF, lightAlpha: 0.05, darkAlpha: 0.045)
}

enum Accent {
    static let cyan = Color.adaptive(light: 0x0B7C92, dark: 0x4CD9F5)
    static let violet = Color.adaptive(light: 0x7C3AED, dark: 0xA78BFA)
    static let mint = Color.adaptive(light: 0x0F766E, dark: 0x4EE0C1)
    static let amber = Color.adaptive(light: 0xB45309, dark: 0xFFC857)
    static let blue = Color.adaptive(light: 0x2563EB, dark: 0x6AA8FF)
    static let rose = Color.adaptive(light: 0xE11D48, dark: 0xFF7A93)

    static func forUsage(_ fraction: Double) -> Color {
        if fraction >= 0.85 { return rose }
        if fraction >= 0.65 { return amber }
        return mint
    }
}

extension Color {
    static func adaptive(
        light: UInt32,
        dark: UInt32,
        lightAlpha: CGFloat = 1,
        darkAlpha: CGFloat = 1
    ) -> Color {
        Color(
            nsColor: NSColor(name: nil) { appearance in
                let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                return NSColor(hex: isDark ? dark : light).withAlphaComponent(isDark ? darkAlpha : lightAlpha)
            }
        )
    }

    init(hex: UInt32) {
        self.init(nsColor: NSColor(hex: hex))
    }
}

extension NSColor {
    convenience init(hex: UInt32) {
        let red = CGFloat((hex >> 16) & 0xFF) / 255
        let green = CGFloat((hex >> 8) & 0xFF) / 255
        let blue = CGFloat(hex & 0xFF) / 255
        self.init(srgbRed: red, green: green, blue: blue, alpha: 1)
    }
}

extension Font {
    static func metric(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }

    static func label(_ size: CGFloat = 11, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
}

extension View {
    func sectionLabel() -> some View {
        font(.label(10.5, weight: .bold))
            .tracking(1.4)
            .foregroundStyle(Ink.textTertiary)
            .textCase(.uppercase)
    }

    func cardSurface(cornerRadius: CGFloat = 18) -> some View {
        background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Ink.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Ink.stroke, lineWidth: 1)
        )
    }
}

enum Format {
    private static let byteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .memory
        return formatter
    }()

    private static let fileByteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useGB, .useMB]
        formatter.includesUnit = true
        formatter.isAdaptive = true
        return formatter
    }()

    private static let numberFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 0
        return formatter
    }()

    private static let clockFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    private static let shortTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let weekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "EEE · M月d日"
        return formatter
    }()

    static func percent(_ fraction: Double, decimals: Int = 0) -> String {
        let value = min(1, max(0, fraction)) * 100
        return String(format: "%.\(decimals)f%%", value)
    }

    static func number(_ value: Double) -> String {
        numberFormatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
    }

    static func compactMoney(_ value: Double, symbol: String = "¥") -> String {
        let magnitude = abs(value)
        if magnitude >= 100_000_000 {
            return String(format: "%@%.2f亿", symbol, value / 100_000_000)
        }
        if magnitude >= 10_000 {
            return String(format: "%@%.1f万", symbol, value / 10_000)
        }
        if magnitude >= 1_000 {
            return String(format: "%@%.0f", symbol, value)
        }
        return String(format: "%@%.2f", symbol, value)
    }

    static func speed(_ bytesPerSecond: Double) -> String {
        let value = max(0, bytesPerSecond)
        let units = ["B/s", "KB/s", "MB/s", "GB/s"]
        var amount = value
        var index = 0
        while amount >= 1024, index < units.count - 1 {
            amount /= 1024
            index += 1
        }
        if index == 0 {
            return "\(Int(amount)) \(units[index])"
        }
        return String(format: "%.1f %@", amount, units[index])
    }

    static func bytes(_ value: UInt64) -> String {
        byteFormatter.string(fromByteCount: Int64(value))
    }

    static func bytes(_ value: Double) -> String {
        bytes(UInt64(max(0, value)))
    }

    static func uptime(_ interval: TimeInterval) -> String {
        let seconds = Int(interval)
        let days = seconds / 86_400
        let hours = (seconds % 86_400) / 3_600
        let minutes = (seconds % 3_600) / 60

        if days > 0 {
            return "\(days) 天 \(hours) 小时"
        }
        if hours > 0 {
            return "\(hours) 小时 \(minutes) 分"
        }
        return "\(minutes) 分钟"
    }

    static func clock(_ date: Date) -> String {
        clockFormatter.string(from: date)
    }

    static func shortTime(_ date: Date) -> String {
        shortTimeFormatter.string(from: date)
    }

    static func weekdayDate(_ date: Date) -> String {
        weekdayFormatter.string(from: date)
    }

    static func relative(_ date: Date) -> String {
        let seconds = Int(Date().timeIntervalSince(date))
        if seconds < 10 { return "刚刚" }
        if seconds < 60 { return "\(seconds) 秒前" }
        if seconds < 3_600 { return "\(seconds / 60) 分钟前" }
        return shortTime(date)
    }

    static func bytesShort(_ value: UInt64) -> String {
        fileByteFormatter.string(fromByteCount: Int64(value))
    }
}
