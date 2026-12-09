import SwiftUI

/// Design tokens (docs/brand/README.md). Prefer system semantic colours and materials;
/// these are the few brand values on top.
public enum Brand {
    /// The accent: active spoke, the hub of the mark, the default tint.
    public static let ember = Color(red: 1.0, green: 0x5B / 255, blue: 0x1F / 255)
    /// Accent for text and links on light backgrounds (AA contrast).
    public static let emberDeep = Color(red: 0xC2 / 255, green: 0x41 / 255, blue: 0x0C / 255)
}

public enum Spacing {
    public static let xxSmall: CGFloat = 4
    public static let xSmall: CGFloat = 8
    public static let small: CGFloat = 12
    public static let medium: CGFloat = 16
    public static let large: CGFloat = 24
    public static let xLarge: CGFloat = 32
    public static let xxLarge: CGFloat = 48
}

public enum Radius {
    public static let small: CGFloat = 8
    public static let medium: CGFloat = 14
    public static let large: CGFloat = 22
}

public enum Motion {
    /// Opening and closing surfaces.
    public static let surface = Animation.spring(response: 0.32, dampingFraction: 0.82)
    /// Highlight changes while pointing at spokes.
    public static let highlight = Animation.spring(response: 0.18, dampingFraction: 0.9)
    /// Step transitions in flows.
    public static let step = Animation.smooth(duration: 0.35)
}
