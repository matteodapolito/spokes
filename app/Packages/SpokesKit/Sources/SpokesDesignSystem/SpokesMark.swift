import SwiftUI

/// The Spokes mark: an ember hub with radiating spokes. Drawn, so it stays sharp at any size
/// and can animate in onboarding.
public struct SpokesMark: View {
    private let spokes: Int
    private let progress: Double

    /// - Parameter progress: 0...1, how far the spokes have grown (for the welcome animation).
    public init(spokes: Int = 8, progress: Double = 1) {
        self.spokes = spokes
        self.progress = progress
    }

    public var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            let hub = size * 0.18
            let inner = size * 0.2
            let outer = inner + (size * 0.48 - inner) * progress
            ZStack {
                Path { path in
                    for index in 0..<spokes {
                        let angle = Double(index) / Double(spokes) * 2 * .pi - .pi / 2
                        let direction = CGVector(dx: cos(angle), dy: sin(angle))
                        path.move(to: CGPoint(x: center.x + direction.dx * inner, y: center.y + direction.dy * inner))
                        path.addLine(
                            to: CGPoint(x: center.x + direction.dx * outer, y: center.y + direction.dy * outer))
                    }
                }
                .stroke(.primary, style: StrokeStyle(lineWidth: max(1.5, size * 0.07), lineCap: .round))
                Circle()
                    .fill(Brand.ember)
                    .frame(width: hub * 2, height: hub * 2)
                    .position(center)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

#Preview {
    SpokesMark().frame(width: 120, height: 120).padding()
}
