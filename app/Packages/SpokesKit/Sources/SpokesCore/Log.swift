import os

/// One logger per area. Never log selected text or model output (AGENTS.md).
public enum Log {
    private static let subsystem = "app.getspokes.mac"

    public static let app = Logger(subsystem: subsystem, category: "app")
    public static let triggers = Logger(subsystem: subsystem, category: "triggers")
    public static let wheel = Logger(subsystem: subsystem, category: "wheel")
    public static let text = Logger(subsystem: subsystem, category: "text")
    public static let actions = Logger(subsystem: subsystem, category: "actions")
    public static let network = Logger(subsystem: subsystem, category: "network")
    public static let ai = Logger(subsystem: subsystem, category: "ai")
    public static let voice = Logger(subsystem: subsystem, category: "voice")
    public static let configuration = Logger(subsystem: subsystem, category: "configuration")
    public static let updates = Logger(subsystem: subsystem, category: "updates")
}
