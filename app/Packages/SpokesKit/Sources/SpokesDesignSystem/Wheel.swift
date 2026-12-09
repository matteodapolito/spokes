import SpokesCore
import SwiftUI

extension ActionTint {
    /// System colours, so every tint adapts to light, dark and increased contrast.
    public var color: Color {
        switch self {
        case .ember: Brand.ember
        case .amber: .orange
        case .green: .green
        case .teal: .teal
        case .blue: .blue
        case .indigo: .indigo
        case .purple: .purple
        case .pink: .pink
        case .graphite: .gray
        }
    }

    public var title: LocalizedStringKey {
        switch self {
        case .ember: "Ember"
        case .amber: "Amber"
        case .green: "Green"
        case .teal: "Teal"
        case .blue: "Blue"
        case .indigo: "Indigo"
        case .purple: "Purple"
        case .pink: "Pink"
        case .graphite: "Graphite"
        }
    }
}

/// One slice of a ring: the wheel's spokes. Angles are in the wheel's convention (0 = up,
/// clockwise). `gap` is the space between neighbouring slices, in points, the same at the
/// inner and outer edge.
public struct RingSector: Shape {
    public var startAngle: Angle
    public var endAngle: Angle
    public var innerRadius: CGFloat
    public var outerRadius: CGFloat
    public var gap: CGFloat

    public init(startAngle: Angle, endAngle: Angle, innerRadius: CGFloat, outerRadius: CGFloat, gap: CGFloat = 6) {
        self.startAngle = startAngle
        self.endAngle = endAngle
        self.innerRadius = innerRadius
        self.outerRadius = outerRadius
        self.gap = gap
    }

    /// Animating the angles makes the highlight slide around the wheel.
    public var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(startAngle.radians, endAngle.radians) }
        set {
            startAngle = .radians(newValue.first)
            endAngle = .radians(newValue.second)
        }
    }

    public func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        // A full circle (one spoke) is a plain ring: the inner circle runs the other way so it
        // stays a hole under the default (non-zero) fill rule.
        if endAngle.radians - startAngle.radians >= 2 * .pi - 0.0001 {
            path.addArc(
                center: center, radius: outerRadius, startAngle: .zero, endAngle: .degrees(360), clockwise: false)
            path.closeSubpath()
            path.move(to: CGPoint(x: center.x + innerRadius, y: center.y))
            path.addArc(
                center: center, radius: innerRadius, startAngle: .zero, endAngle: .degrees(-360), clockwise: true)
            path.closeSubpath()
            return path
        }
        // SwiftUI's 0° points right; the wheel's points up.
        let quarter = Angle.degrees(90)
        let outerInset = Angle.radians(Double(gap / 2 / outerRadius))
        let innerInset = Angle.radians(Double(gap / 2 / innerRadius))
        path.addArc(
            center: center, radius: outerRadius,
            startAngle: startAngle + outerInset - quarter, endAngle: endAngle - outerInset - quarter,
            clockwise: false
        )
        path.addArc(
            center: center, radius: innerRadius,
            startAngle: endAngle - innerInset - quarter, endAngle: startAngle + innerInset - quarter,
            clockwise: true
        )
        path.closeSubpath()
        return path
    }
}

/// A row of colour swatches for picking an `ActionTint`.
public struct TintPicker: View {
    @Binding var selection: ActionTint

    public init(selection: Binding<ActionTint>) {
        _selection = selection
    }

    public var body: some View {
        HStack(spacing: Spacing.xSmall) {
            ForEach(ActionTint.allCases) { tint in
                Button {
                    selection = tint
                } label: {
                    Circle()
                        .fill(tint.color.gradient)
                        .frame(width: 20, height: 20)
                        .overlay {
                            if tint == selection {
                                Circle().strokeBorder(.primary, lineWidth: 2).padding(-4)
                            }
                        }
                        .padding(4)
                }
                .buttonStyle(.plain)
                .help(Text(tint.title))
                .accessibilityLabel(Text(tint.title))
                .accessibilityAddTraits(tint == selection ? .isSelected : [])
            }
        }
    }
}
