import Foundation

/// Where the user is when the wheel opens.
public struct AppContext: Sendable, Equatable {
    public let appName: String?
    public let bundleIdentifier: String?
    public let processIdentifier: pid_t?
    public let windowTitle: String?

    public init(appName: String?, bundleIdentifier: String?, processIdentifier: pid_t?, windowTitle: String?) {
        self.appName = appName
        self.bundleIdentifier = bundleIdentifier
        self.processIdentifier = processIdentifier
        self.windowTitle = windowTitle
    }

    public static let unknown = AppContext(
        appName: nil, bundleIdentifier: nil, processIdentifier: nil, windowTitle: nil)
}

/// The text the user selected, and how we got it.
public struct TextSelection: Sendable, Equatable {
    public enum Source: Sendable, Equatable {
        case accessibility
        case clipboard
    }

    public let text: String
    public let source: Source

    public init(text: String, source: Source) {
        self.text = text
        self.source = source
    }
}
