import SpokesCore
import SwiftUI

/// The Updates section of General settings.
struct UpdateSettings: View {
    let updates: AppUpdating

    var body: some View {
        Section {
            if updates.isAvailable {
                Toggle("Check for updates automatically", isOn: binding(\.automaticallyChecksForUpdates))
                Toggle("Download and install updates automatically", isOn: binding(\.automaticallyDownloadsUpdates))
                    .disabled(!updates.automaticallyChecksForUpdates)
                Toggle(isOn: binding(\.receivesBetaUpdates)) {
                    Text("Get beta versions")
                    Text("New features a few weeks early, with a few more rough edges.")
                }
                LabeledContent {
                    Button("Check Now") { updates.checkForUpdates() }
                        .disabled(!updates.canCheckForUpdates)
                } label: {
                    Text("Spokes \(Bundle.main.shortVersion)")
                    if let date = updates.lastUpdateCheckDate {
                        Text("Last checked \(date, format: .relative(presentation: .named))")
                    }
                }
            } else {
                Text("Development builds don't update themselves.")
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Updates")
        } footer: {
            if updates.isAvailable {
                Text("Spokes checks GitHub once a day. Updates are signed and notarised.")
            }
        }
    }

    private func binding(_ keyPath: ReferenceWritableKeyPath<AppUpdating, Bool>) -> Binding<Bool> {
        Binding(get: { updates[keyPath: keyPath] }, set: { updates[keyPath: keyPath] = $0 })
    }
}

extension Bundle {
    fileprivate var shortVersion: String {
        object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }
}
