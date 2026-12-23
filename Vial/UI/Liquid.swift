import SwiftUI

/// A fill from the bottom up to `level`, with a gentle wave on its surface. The wave is a
/// fraction of the height unless `amplitude` gives it in points.
nonisolated struct Liquid: Shape {
    var level: Double
    var amplitude: CGFloat?

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let top = rect.maxY - rect.height * min(max(level, 0), 1)
        let amplitude = level >= 1 ? 0 : self.amplitude ?? rect.height * 0.08
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: top))
        path.addQuadCurve(to: CGPoint(x: rect.midX, y: top),
                          control: CGPoint(x: rect.minX + rect.width / 4, y: top - amplitude))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: top),
                          control: CGPoint(x: rect.maxX - rect.width / 4, y: top + amplitude))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
