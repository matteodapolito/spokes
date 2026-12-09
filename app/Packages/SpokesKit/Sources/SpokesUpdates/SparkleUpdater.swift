import Foundation
import Observation
import Sparkle
import SpokesCore

/// Updates Spokes with Sparkle from the appcast that the release workflow publishes on GitHub
/// Pages (`SUFeedURL` in Info.plist). Every update is signed with the EdDSA key whose public
/// half is `SUPublicEDKey`, on top of Developer ID signing and notarisation.
///
/// Spokes lives in the menu bar, so a scheduled check that finds an update doesn't put a window
/// in front of the user: it sets `pendingUpdateVersion`, which the menu shows, and Sparkle's
/// window appears when the user asks for it ("gentle reminders").
@MainActor
@Observable
public final class SparkleUpdater: NSObject, AppUpdating {
    public let isAvailable = true
    public private(set) var canCheckForUpdates = false
    public private(set) var pendingUpdateVersion: String?
    public private(set) var lastUpdateCheckDate: Date?

    public var automaticallyChecksForUpdates: Bool {
        didSet { updater.automaticallyChecksForUpdates = automaticallyChecksForUpdates }
    }

    public var automaticallyDownloadsUpdates: Bool {
        didSet { updater.automaticallyDownloadsUpdates = automaticallyDownloadsUpdates }
    }

    public var receivesBetaUpdates: Bool {
        didSet {
            UserDefaults.standard.set(receivesBetaUpdates, forKey: Self.betaKey)
            // Look again at once, so switching it on offers the current beta.
            if receivesBetaUpdates, automaticallyChecksForUpdates { updater.checkForUpdatesInBackground() }
        }
    }

    // Read off the main actor by Sparkle's delegate callbacks, hence a defaults key and not state.
    private nonisolated static let betaKey = "receivesBetaUpdates"
    private nonisolated static let betaChannel = "beta"

    @ObservationIgnored private var controller: SPUStandardUpdaterController!
    @ObservationIgnored private var observations: [NSKeyValueObservation] = []
    private var updater: SPUUpdater { controller.updater }

    override public init() {
        automaticallyChecksForUpdates = true
        automaticallyDownloadsUpdates = false
        receivesBetaUpdates = UserDefaults.standard.bool(forKey: Self.betaKey)
        super.init()
        controller = SPUStandardUpdaterController(
            startingUpdater: true, updaterDelegate: self, userDriverDelegate: self)
        automaticallyChecksForUpdates = updater.automaticallyChecksForUpdates
        automaticallyDownloadsUpdates = updater.automaticallyDownloadsUpdates
        observe()
    }

    public func checkForUpdates() {
        controller.checkForUpdates(nil)
    }

    /// Sparkle changes these on the main thread and posts KVO there.
    private func observe() {
        observations = [
            updater.observe(\.canCheckForUpdates, options: [.initial, .new]) { [weak self] updater, _ in
                MainActor.assumeIsolated { self?.canCheckForUpdates = updater.canCheckForUpdates }
            },
            updater.observe(\.lastUpdateCheckDate, options: [.initial, .new]) { [weak self] updater, _ in
                MainActor.assumeIsolated { self?.lastUpdateCheckDate = updater.lastUpdateCheckDate }
            },
        ]
    }
}

extension SparkleUpdater: SPUUpdaterDelegate {
    nonisolated public func allowedChannels(for updater: SPUUpdater) -> Set<String> {
        UserDefaults.standard.bool(forKey: Self.betaKey) ? [Self.betaChannel] : []
    }

    nonisolated public func updater(_ updater: SPUUpdater, didAbortWithError error: any Error) {
        let code = (error as NSError).code
        // "No update found" also ends here; it isn't a failure.
        guard code != Int(SUError.noUpdateError.rawValue) else { return }
        Log.updates.error("Update check failed with code \(code, privacy: .public)")
    }
}

extension SparkleUpdater: SPUStandardUserDriverDelegate {
    nonisolated public var supportsGentleScheduledUpdateReminders: Bool { true }

    nonisolated public func standardUserDriverShouldHandleShowingScheduledUpdate(
        _ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool
    ) -> Bool {
        // Show Sparkle's window only if it would appear right after launch; otherwise the menu
        // shows the update and the user opens it when it suits them.
        immediateFocus
    }

    nonisolated public func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState
    ) {
        let version = update.displayVersionString
        MainActor.assumeIsolated {
            pendingUpdateVersion = handleShowingUpdate || state.userInitiated ? nil : version
            Log.updates.info("Update \(version, privacy: .public) found")
        }
    }

    nonisolated public func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        MainActor.assumeIsolated { pendingUpdateVersion = nil }
    }

    nonisolated public func standardUserDriverWillFinishUpdateSession() {
        MainActor.assumeIsolated { pendingUpdateVersion = nil }
    }
}
