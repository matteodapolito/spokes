import CoreGraphics
import SpokesWheel
import Testing

@Suite struct WheelGeometryTests {
    let geometry = WheelGeometry(count: 4, center: CGPoint(x: 200, y: 200))

    @Test func firstSpokeSitsAtTheTop() {
        let top = geometry.position(of: 0)
        #expect(abs(top.x - 200) < 0.001)
        #expect(abs(top.y - 96) < 0.001)
    }

    @Test func spokesGoClockwise() {
        let right = geometry.position(of: 1)
        #expect(abs(right.x - 304) < 0.001)
        #expect(abs(right.y - 200) < 0.001)
    }

    @Test(arguments: [
        (CGPoint(x: 200, y: 100), 0),
        (CGPoint(x: 300, y: 200), 1),
        (CGPoint(x: 200, y: 300), 2),
        (CGPoint(x: 100, y: 200), 3),
        (CGPoint(x: 280, y: 110), 0),  // 42°, still nearer the top spoke
    ])
    func pointerPicksTheNearestSpoke(point: CGPoint, expected: Int) {
        #expect(geometry.index(at: point) == expected)
    }

    @Test func deadZonePicksNothing() {
        #expect(geometry.index(at: CGPoint(x: 210, y: 205)) == nil)
    }

    @Test func emptyWheelPicksNothing() {
        #expect(WheelGeometry(count: 0, center: .zero).index(at: CGPoint(x: 100, y: 0)) == nil)
    }
}
