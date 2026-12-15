import SwiftUI

struct Sparkline: View {
    var values: [Double]
    var color: Color
    var fixedMax: Double?
    var showsFill = true
    var lineWidth: CGFloat = 1.6

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let maximum = max(fixedMax ?? values.max() ?? 1, 0.0001)
            let points = points(in: size, maximum: maximum)

            ZStack {
                if showsFill, points.count > 1 {
                    fillPath(points, in: size)
                        .fill(
                            LinearGradient(
                                colors: [color.opacity(0.24), color.opacity(0.015)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }

                linePath(points)
                    .stroke(
                        LinearGradient(
                            colors: [color.opacity(0.65), color],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
                    )

                if let last = points.last {
                    Circle()
                        .fill(color)
                        .frame(width: 4, height: 4)
                        .position(last)
                }
            }
        }
    }

    private func points(in size: CGSize, maximum: Double) -> [CGPoint] {
        guard size.width > 0, size.height > 0 else { return [] }

        let values = values.isEmpty ? [0, 0] : values
        let count = max(values.count, 2)
        let step = values.count > 1 ? size.width / CGFloat(count - 1) : 0
        return values.enumerated().map { index, value in
            let normalized = min(1, max(0, value / maximum))
            return CGPoint(
                x: CGFloat(index) * step,
                y: size.height - CGFloat(normalized) * size.height
            )
        }
    }

    private func linePath(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
        return path
    }

    private func fillPath(_ points: [CGPoint], in size: CGSize) -> Path {
        var path = linePath(points)
        guard let last = points.last, let first = points.first else { return path }
        path.addLine(to: CGPoint(x: last.x, y: size.height))
        path.addLine(to: CGPoint(x: first.x, y: size.height))
        path.closeSubpath()
        return path
    }
}

struct UsageBar: View {
    var value: Double
    var color: Color
    var height: CGFloat = 6
    var track: Color = Ink.stroke

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width * min(1, max(0, value))
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [color.opacity(0.72), color],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(height, width))
            }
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
                    .shadow(color: color.opacity(0.7), radius: 3)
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
