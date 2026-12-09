import AppKit
import SpokesCore
import SwiftUI

/// Picks the language of Spokes itself. A change applies after a relaunch, offered right here.
public struct AppLanguagePicker: View {
    @State private var selection = AppLanguage.selected
    private let onChange: (AppLanguage) -> Void

    /// `onChange` runs after the choice is saved (e.g. to match the default writing language).
    public init(onChange: @escaping (AppLanguage) -> Void = { _ in }) {
        self.onChange = onChange
    }

    private var needsRelaunch: Bool { selection.resolved != AppLanguage.displayed }

    public var body: some View {
        HStack(spacing: Spacing.small) {
            Picker("Language", selection: $selection) {
                ForEach(AppLanguage.allCases) { Text($0.title).tag($0) }
            }
            .fixedSize()
            .onChange(of: selection) { _, language in
                AppLanguage.select(language)
                onChange(language)
            }
            if needsRelaunch {
                Button("Restart Spokes") { Self.relaunch() }
                    .buttonStyle(.glassProminent)
                    .tint(Brand.ember)
            }
        }
        .animation(Motion.step, value: needsRelaunch)
    }

    /// Quit and open again once this process has exited, so only one Spokes runs at a time.
    static func relaunch() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [
            "-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.1; done; /usr/bin/open \"$2\"", "spokes-relaunch",
            String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath,
        ]
        do {
            try process.run()
            NSApp.terminate(nil)
        } catch {
            Log.app.error("Could not relaunch: \(error.localizedDescription, privacy: .public)")
        }
    }
}
