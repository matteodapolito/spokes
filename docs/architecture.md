# Architecture

Spokes is one deployable: the native macOS app. AI actions run on the user's own key, straight
from the Mac to the provider. There is no Spokes server, so anyone can verify where the text
goes by reading this repository.

```
┌──────────────────────── macOS app (Swift 6) ────────────────────────┐
│ Trigger ──► WheelController ──► ActionEngine ──► Output (replace,   │
│ (force click,   (glass panel     │  utility actions  copy, preview)  │
│  multitouch,     at cursor)      │                                   │
│  hotkey)                         └─► IntelligenceServing ─HTTPS/SSE──┼──► the user's provider
│ TextBridge: Accessibility + pasteboard   ContextProvider: app, window │   (Anthropic, OpenAI,
│ SpeechCapture: microphone → on-device transcript                      │    Gemini, OpenRouter,
│ AISetupStore: provider, model; key in Keychain                        │    or a local server)
└──────────────────────────────────────────────────────────────────────┘
```

## macOS app

Built with XcodeGen (`app/project.yml`) so the project file is reproducible and merge-free. The
app target is thin; every feature is a local Swift package under `app/Packages/`.

| Package | Responsibility | Key system APIs |
|---|---|---|
| `SpokesCore` | Domain models (`Action`, `Profile`, `TriggerKind`, `AIProvider`, setup questions), protocols for every system/network boundary (`IntelligenceServing`, `SpeechCapturing`, `SecretStoring`), the Keychain, logging, the configuration store, the app language | `Observation`, `OSLog`, `Security` |
| `SpokesDesignSystem` | Tokens, glass components, icons, the action setup flow and permission card patterns | SwiftUI, `glassEffect`, `GlassEffectContainer` |
| `SpokesTriggers` | One `TriggerSource` per kind, emitting `TriggerEvent(location:)`; a `TriggerCoordinator` that runs the user's choice | `CGEventTap` (force click via pressure stage, modifier-click), Carbon hotkeys, `MultitouchSupport.framework` (private, loaded with `dlopen`; see [Trackpad triggers](#trackpad-triggers)) |
| `SpokesWheel` | The radial panel: layout, hit-testing by angle, flick selection, keyboard, animations | `NSPanel` non-activating at `.popUpMenu` level, SwiftUI |
| `SpokesTextBridge` | Read the selection and replace it; borrow and restore the clipboard | `AXUIElement` (`kAXSelectedTextAttribute`), `AXManualAccessibility` for Electron apps, `CGEvent` ⌘C/⌘V, `NSPasteboard` |
| `SpokesContext` | Frontmost app, window title, browser URL → the active `Profile` | `NSWorkspace`, Accessibility |
| `SpokesNetworking` | The server-sent events parser the provider clients stream through | Foundation |
| `SpokesActions` | `ActionEngine`, one runner per action type (AI text, open URL, Shortcut, snippet, script), prompt templates, `HumanText` clean-up of model output | `NSWorkspace`, `Process`, `NSAppleScript` |
| `SpokesVoice` | `LiveSpeechCapture`: microphone audio to an on-device transcript for voice actions, with the level for the meter; downloads the language's speech model on first use | `AVAudioEngine`, `SpeechAnalyzer` / `SpeechTranscriber`, `AssetInventory` |
| `SpokesIntelligence` | `AISetupStore` (provider, model, key), the two provider clients (Anthropic Messages; OpenAI-compatible Chat Completions for OpenAI, Gemini, OpenRouter and local servers), `ModelCatalog` (each provider's `/models`), the shared connection form | `URLSession` bytes (SSE), Keychain |
| `SpokesPermissions` | Status and polling of Accessibility, microphone access, deep links to System Settings | `AXIsProcessTrustedWithOptions`, `AVCaptureDevice` |
| `SpokesOnboarding` | The first-run flow, including the app language | SwiftUI |
| `SpokesSettings` | The Settings window: General, Actions, Profiles, AI | SwiftUI `TabView` |
| `SpokesUpdates` | `SparkleUpdater`, the live `AppUpdating`: scheduled checks with gentle reminders for a menu bar app, the beta channel; `DisabledUpdater` for development builds | [Sparkle](https://sparkle-project.org) 2 |

The app target (`app/Spokes`) holds `SpokesApp` (a `MenuBarExtra` + `Settings` scene,
`LSUIElement`), `AppEnvironment` (the composition root that builds the live implementations
of every protocol), and assets.

### The run of an action
1. A `TriggerSource` fires with the cursor location.
2. `ContextProvider` resolves the active profile; `TextBridge` reads the selection (AX first,
   clipboard fallback) without changing focus.
3. `WheelController` shows the spokes for that context; the user picks one.
4. `ActionEngine` runs it. AI actions go to the service `AISetupStore` builds for the user's
   provider and model, which streams the result straight back. With no provider connected,
   the action opens Settings › AI.
5. The output mode applies: replace (AX write, or ⌘V with the clipboard restored), copy, or
   preview.

### Configuration storage
Actions and profiles are `Codable` documents in
`~/Library/Application Support/Spokes/` (human-readable JSON, versioned schema, migrations on
load). Preferences in `UserDefaults`, including the AI provider and model. Secrets in the
Keychain, on this Mac only (`WhenUnlockedThisDeviceOnly`, never synchronizable): one API key
per provider.

### Trackpad triggers
macOS has no public API for global raw touches. Force click pressure is visible to a
`CGEventTap` (the pressure stage of mouse events); finger contacts are only available through
the private `MultitouchSupport.framework`, used for years by BetterTouchTool, Jitouch and
MiddleClick. Spokes loads it at runtime with `dlopen` behind a small adapter. If a macOS update
breaks it, the multitouch trigger reports itself unavailable and onboarding offers the others;
the keyboard shortcut always works. A three-finger tap needs the system "Look up" gesture off,
which onboarding explains.

### AI providers
Providers sit behind `IntelligenceServing`. Two wire formats cover them all: the Anthropic
Messages API, and the OpenAI-compatible Chat Completions API (OpenAI, Gemini's compatible
endpoint, OpenRouter, Ollama, LM Studio or any custom base URL). The model list comes from the
provider's `/models` endpoint, so the app ships no model id. Consumer chat subscriptions are
not supported: they have no API access, and reusing their sign-in breaks the providers' terms.

## Security and privacy
See [privacy.md](privacy.md) for the user-facing version.
- The user's key is stored in the Keychain, sent only to its provider, never logged or
  exported.
- Selected text, dictation and model output go only to that provider and are never stored or
  logged. Provider error bodies are never logged (they may echo the text): only the provider
  and the status code.
- Dictation is transcribed on the Mac; audio is never stored or sent.

## Distribution
Outside the Mac App Store, because the App Sandbox blocks Accessibility control of other apps
and private frameworks are not allowed there: hardened runtime, no sandbox, Developer ID signing,
notarisation and a DMG attached to a GitHub Release. Pushing a `v*` tag runs
`.github/workflows/release.yml`; see [releasing.md](releasing.md).

Updates use Sparkle. Each DMG is also signed with an EdDSA key; publishing a release
regenerates the appcast from the published releases and deploys it to GitHub Pages
(`appcast.yml`, `scripts/appcast.py`). Pre-releases are on Sparkle's `beta` channel, offered
only to users who opt in. Development builds use `DisabledUpdater`, so they never replace
themselves with a release.
