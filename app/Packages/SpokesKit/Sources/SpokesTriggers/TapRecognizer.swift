import CoreGraphics
import Foundation

/// Recognises a quick N-finger tap from trackpad contact frames. Pure logic, no I/O.
///
/// A tap is: fingers land, at most `fingers` of them at once, they barely move, and all lift
/// within `maxDuration`. Swipes (movement) and rests (duration) are ignored.
public struct TapRecognizer: Sendable {
    public struct Frame: Sendable {
        public let timestamp: Double
        public let fingerCount: Int
        /// Mean normalised position (0...1) of the touching fingers.
        public let centroid: CGPoint

        public init(timestamp: Double, fingerCount: Int, centroid: CGPoint) {
            self.timestamp = timestamp
            self.fingerCount = fingerCount
            self.centroid = centroid
        }
    }

    public let fingers: Int
    public let maxDuration: Double
    public let maxMovement: CGFloat

    private var startTime: Double?
    private var maxCount = 0
    private var anchor: CGPoint?
    private var moved = false

    public init(fingers: Int, maxDuration: Double = 0.28, maxMovement: CGFloat = 0.04) {
        self.fingers = fingers
        self.maxDuration = maxDuration
        self.maxMovement = maxMovement
    }

    /// Feed one frame; returns true on the frame that completes a tap.
    public mutating func process(_ frame: Frame) -> Bool {
        if frame.fingerCount == 0 {
            defer { reset() }
            guard let startTime else { return false }
            return maxCount == fingers && !moved && frame.timestamp - startTime <= maxDuration
        }

        if startTime == nil { startTime = frame.timestamp }
        if frame.fingerCount > maxCount {
            // More fingers landed: measure movement from the new full set.
            maxCount = frame.fingerCount
            anchor = frame.centroid
        } else if frame.fingerCount == maxCount, let anchor {
            let distance = hypot(frame.centroid.x - anchor.x, frame.centroid.y - anchor.y)
            if distance > maxMovement { moved = true }
        }
        return false
    }

    private mutating func reset() {
        startTime = nil
        maxCount = 0
        anchor = nil
        moved = false
    }
}
