import Foundation
import Observation
import SpokesCore

/// The updater of development builds: they never replace themselves with a release.
@MainActor
@Observable
public final class DisabledUpdater: AppUpdating {
    public let isAvailable = false
    public let canCheckForUpdates = false
    public let lastUpdateCheckDate: Date? = nil
    public let pendingUpdateVersion: String? = nil
    public var automaticallyChecksForUpdates = false
    public var automaticallyDownloadsUpdates = false
    public var receivesBetaUpdates = false

    public init() {}

    public func checkForUpdates() {}
}
