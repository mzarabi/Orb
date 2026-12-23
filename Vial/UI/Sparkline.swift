import SwiftUI

/// A line through `values`, oldest on the left. Values are scaled against `ceiling`, or against
/// their own maximum (at least `floor`) when no ceiling is given.
nonisolated struct Sparkline: Shape {
    var values: [Double]
    var ceiling: Double?
    var floor: Double = 0
    /// The value drawn at the bottom edge, for metrics that never reach zero (temperature).
    var bottom: Double = 0
    /// How many samples the full width stands for, so a short history starts at the right.
    var capacity: Int

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard values.count > 1 else { return path }
        let top = ceiling ?? max(values.max() ?? 0, floor)
        guard top > bottom else { return path }
        let step = rect.width / CGFloat(max(capacity - 1, 1))
        let startX = rect.maxX - step * CGFloat(values.count - 1)
        for (index, value) in values.enumerated() {
            let point = CGPoint(x: startX + step * CGFloat(index),
                                y: rect.maxY - rect.height * CGFloat(min(max((value - bottom) / (top - bottom), 0), 1)))
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }
}

/// The area under a sparkline, for a soft fill beneath the line.
nonisolated struct SparklineArea: Shape {
    var line: Sparkline

    func path(in rect: CGRect) -> Path {
        var path = line.path(in: rect)
        guard let last = path.currentPoint, line.values.count > 1 else { return path }
        let step = rect.width / CGFloat(max(line.capacity - 1, 1))
        let startX = rect.maxX - step * CGFloat(line.values.count - 1)
        path.addLine(to: CGPoint(x: last.x, y: rect.maxY))
        path.addLine(to: CGPoint(x: startX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
