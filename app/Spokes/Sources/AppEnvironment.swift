import Foundation
import SpokesActions
import SpokesContext
import SpokesCore
import SpokesIntelligence
import SpokesPermissions
import SpokesTextBridge
import SpokesTriggers
import SpokesUpdates
import SpokesVoice
import SpokesWheel

/// The composition root: builds every live dependency once. Nothing else in the app creates
/// a service; tests build their own graph from fakes.
///
/// AI runs on the user's own key, straight from this Mac to the provider: the app
/// talks to no Spokes server. Updates come from GitHub; development builds never update.
@MainActor
final class AppEnvironment {
    let configuration: ConfigurationStore
    let permissions: PermissionsCenter
    let triggers: TriggerCoordinator
    let wheel: WheelPresenter
    let textBridge: AccessibilityTextBridge
    let context: ContextProviding
    let ai: AISetupStore
    let voice: SpeechCapturing
    let updates: AppUpdating
    let isMultitouchAvailable: Bool

    init() {
        let secrets = Keychain()
        configuration = ConfigurationStore()
        permissions = PermissionsCenter()
        triggers = TriggerCoordinator()
        wheel = WheelPresenter()
        textBridge = AccessibilityTextBridge()
        context = FrontmostContextProvider()
        ai = AISetupStore(secrets: secrets)
        voice = LiveSpeechCapture()
        #if DEBUG
            updates = DisabledUpdater()
        #else
            updates = SparkleUpdater()
        #endif
        isMultitouchAvailable = TriggerCoordinator.isMultitouchAvailable
    }

    /// An engine for the next run, on the provider the user connected.
    func makeEngine() -> ActionEngine {
        ActionEngine(intelligence: ai.makeService())
    }
}
