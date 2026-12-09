import CoreGraphics
import Testing

@testable import SpokesTriggers

@Suite struct TapRecognizerTests {
    private func frame(_ time: Double, _ count: Int, _ x: CGFloat = 0.5) -> TapRecognizer.Frame {
        .init(timestamp: time, fingerCount: count, centroid: CGPoint(x: x, y: 0.5))
    }

    @Test func quickThreeFingerTapIsRecognised() {
        var recognizer = TapRecognizer(fingers: 3)
        let r1 = recognizer.process(frame(0.00, 2))
        #expect(!r1)
        let r2 = recognizer.process(frame(0.02, 3))
        #expect(!r2)
        let r3 = recognizer.process(frame(0.10, 3))
        #expect(!r3)
        let r4 = recognizer.process(frame(0.15, 0))
        #expect(r4)
    }

    @Test func slowRestIsIgnored() {
        var recognizer = TapRecognizer(fingers: 3)
        _ = recognizer.process(frame(0.0, 3))
        let r5 = recognizer.process(frame(0.6, 0))
        #expect(!r5)
    }

    @Test func swipeIsIgnored() {
        var recognizer = TapRecognizer(fingers: 3)
        _ = recognizer.process(frame(0.00, 3, 0.3))
        _ = recognizer.process(frame(0.05, 3, 0.5))
        let r6 = recognizer.process(frame(0.10, 0))
        #expect(!r6)
    }

    @Test func wrongFingerCountIsIgnored() {
        var recognizer = TapRecognizer(fingers: 3)
        _ = recognizer.process(frame(0.00, 4))
        let r7 = recognizer.process(frame(0.10, 0))
        #expect(!r7)
    }

    @Test func recognizerResetsBetweenTaps() {
        var recognizer = TapRecognizer(fingers: 3)
        _ = recognizer.process(frame(0.0, 3))
        let r8 = recognizer.process(frame(0.1, 0))
        #expect(r8)
        _ = recognizer.process(frame(1.0, 3))
        let r9 = recognizer.process(frame(1.1, 0))
        #expect(r9)
    }

    @Test func fingerStructMatchesTheFrameworkLayout() {
        #expect(MemoryLayout<MTFinger>.stride == 96)
    }
}
