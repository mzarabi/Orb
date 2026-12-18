import SwiftUI

/// The orb: a ring with liquid inside it. `level` is 0...1 of the inner circle's height.
struct OrbGlyph: View {
    var level: Double
    var lineWidth: CGFloat = 1.5

    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let gap = size * 0.16
            ZStack {
                Circle().strokeBorder(lineWidth: lineWidth)
                Liquid(level: level)
                    .clipShape(Circle())
                    .padding(gap)
            }
            .frame(width: size, height: size)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// A fill from the bottom up to `level`, with a gentle wave on its surface.
nonisolated struct Liquid: Shape {
    var level: Double

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let top = rect.maxY - rect.height * min(max(level, 0), 1)
        let amplitude = level >= 1 ? 0 : rect.height * 0.08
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
