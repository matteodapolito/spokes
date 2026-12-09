import CoreGraphics
import Foundation

/// Where spokes sit and which one a pointer is aiming at. Pure math, unit-tested.
///
/// Spokes are laid out clockwise from the top. Coordinates are view coordinates (y grows down)
/// relative to the wheel's frame.
public struct WheelGeometry: Sendable, Equatable {
    public let count: Int
    public let center: CGPoint
    /// Distance of each spoke's centre from the hub.
    public let radius: CGFloat
    /// Inside this distance nothing is highlighted, so a small jitter does not pick a spoke.
    public let deadZone: CGFloat

    public init(count: Int, center: CGPoint, radius: CGFloat = 104, deadZone: CGFloat = 28) {
        self.count = count
        self.center = center
        self.radius = radius
        self.deadZone = deadZone
    }

    /// Angle of spoke `index`, radians, 0 = up, clockwise.
    public func angle(of index: Int) -> Double {
        guard count > 0 else { return 0 }
        return Double(index) / Double(count) * 2 * .pi
    }

    public func position(of index: Int) -> CGPoint {
        let angle = angle(of: index)
        return CGPoint(x: center.x + radius * sin(angle), y: center.y - radius * cos(angle))
    }

    /// The spoke the pointer aims at: the nearest by angle, or nil inside the dead zone.
    public func index(at point: CGPoint) -> Int? {
        guard count > 0 else { return nil }
        let dx = point.x - center.x
        let dy = center.y - point.y
        guard hypot(dx, dy) >= deadZone else { return nil }
        var angle = atan2(dx, dy)  // 0 = up, clockwise positive
        if angle < 0 { angle += 2 * .pi }
        let sector = 2 * Double.pi / Double(count)
        return Int((angle + sector / 2) / sector) % count
    }
}
