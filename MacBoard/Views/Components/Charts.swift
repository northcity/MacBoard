import SwiftUI

struct Sparkline: View {
    var values: [Double]
    var color: Color
    var fixedMax: Double?
    var showsFill = true
    var lineWidth: CGFloat = 1.6

    var body: some View {
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }

            let samples = values.isEmpty ? [0.0, 0.0] : values
            let maximum = max(fixedMax ?? samples.max() ?? 1, 0.0001)
            let count = max(samples.count, 2)
            let step = samples.count > 1 ? size.width / CGFloat(count - 1) : 0

            var line = Path()
            var points: [CGPoint] = []
            points.reserveCapacity(samples.count)

            for (index, value) in samples.enumerated() {
                let normalized = min(1, max(0, value / maximum))
                let point = CGPoint(
                    x: CGFloat(index) * step,
                    y: size.height - CGFloat(normalized) * size.height
                )
                points.append(point)
                if index == 0 {
                    line.move(to: point)
                } else {
                    line.addLine(to: point)
                }
            }

            if showsFill, points.count > 1, let first = points.first, let last = points.last {
                var fill = line
                fill.addLine(to: CGPoint(x: last.x, y: size.height))
                fill.addLine(to: CGPoint(x: first.x, y: size.height))
                fill.closeSubpath()
                context.fill(
                    fill,
                    with: .linearGradient(
                        Gradient(colors: [color.opacity(0.24), color.opacity(0.015)]),
                        startPoint: .zero,
                        endPoint: CGPoint(x: 0, y: size.height)
                    )
                )
            }

            context.stroke(
                line,
                with: .linearGradient(
                    Gradient(colors: [color.opacity(0.65), color]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: size.width, y: 0)
                ),
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
            )

            if let last = points.last {
                let dot = Path(
                    ellipseIn: CGRect(x: last.x - 2, y: last.y - 2, width: 4, height: 4)
                )
                context.fill(dot, with: .color(color))
            }
        }
    }
}

struct UsageBar: View {
    var value: Double
    var color: Color
    var height: CGFloat = 6
    var track: Color = Ink.stroke

    var body: some View {
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }

            let radius = size.height / 2
            let bounds = CGRect(origin: .zero, size: size)
            let trackPath = RoundedRectangle(cornerRadius: radius, style: .continuous)
                .path(in: bounds)
            context.fill(trackPath, with: .color(track))

            let fillWidth = max(size.height, size.width * min(1, max(0, value)))
            var fillPath = Path()
            fillPath.addRect(CGRect(x: 0, y: 0, width: fillWidth, height: size.height))

            context.clip(to: trackPath)
            context.fill(
                fillPath,
                with: .linearGradient(
                    Gradient(colors: [color.opacity(0.72), color]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: fillWidth, y: 0)
                )
            )
        }
        .frame(height: height)
    }
}

struct RingGauge: View {
    var value: Double
    var color: Color
    var lineWidth: CGFloat = 9

    var body: some View {
        ZStack {
            Circle()
                .stroke(Ink.stroke, style: StrokeStyle(lineWidth: lineWidth))
            Circle()
                .trim(from: 0, to: max(0.004, min(1, value)))
                .stroke(
                    AngularGradient(
                        colors: [color.opacity(0.45), color, color.opacity(0.9)],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
        }
    }
}

struct StatusPill: View {
    var text: String
    var color: Color
    var showsDot = true

    var body: some View {
        HStack(spacing: 6) {
            if showsDot {
                Circle()
                    .fill(color)
                    .frame(width: 5, height: 5)
            }
            Text(text)
                .font(.label(10.5, weight: .semibold))
                .foregroundStyle(color)
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(
            Capsule().fill(color.opacity(0.11))
        )
        .overlay(
            Capsule().stroke(color.opacity(0.18), lineWidth: 1)
        )
        .fixedSize()
    }
}
