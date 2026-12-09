# AGENTS.md

The shared, tool-agnostic contract for anyone working on **Spokes**: a native macOS app that
opens a radial wheel of actions around the cursor. Spokes is open source (MIT) and free; AI
actions run on the user's own key and there is no Spokes server. Human-oriented docs
live in `README.md`, `CONTRIBUTING.md` and `docs/`. `CLAUDE.md` only imports this file.

## Layout

```
app/                    macOS app
  project.yml           XcodeGen spec: the .xcodeproj is generated, never committed
  Spokes/               app target: entry point, composition root, Info.plist, assets
  Packages/             local Swift packages, one per module (see docs/architecture.md)
docs/                   user docs (one page per feature), architecture, debugging, releasing
scripts/                dev.sh (make dev), release.sh and changelog.py (make release)
cliff.toml              how release notes are generated from Conventional Commits
Makefile                install / dev / check / test / release
```

## Language

Code, identifiers, comments, commit messages and docs are in **English**. UI copy is English
first and localised through String Catalogs (`Localizable.xcstrings`); never hard-code a
user-facing string outside a catalog.

## macOS app rules

- **Target macOS 26 only.** Use the current SDK directly (Liquid Glass, `@Observable`,
  Swift concurrency). No `#available` branches for older systems.
- **Swift 6 strict concurrency.** UI state is `@MainActor`; event taps and multitouch callbacks
  hop to the main actor explicitly. No `@unchecked Sendable` without a comment explaining why.
- **One module, one responsibility.** Feature code lives in `app/Packages/<Module>`. The app
  target only composes modules (`AppEnvironment`) and owns lifecycle. A module depends on
  `SpokesCore` and on protocols, never on another feature module's concrete types.
- **Protocols at the boundaries.** Every system or network dependency (Accessibility,
  pasteboard, event taps, multitouch, HTTP, Keychain) sits behind a protocol in `SpokesCore`
  so features can be tested with fakes.
- **Native UI, design system first.** Screens are built from `SpokesDesignSystem` components
  and tokens. Prefer system controls (`Form`, `Settings`, `Toggle`, `Picker`, SF Symbols) and
  system materials (`glassEffect`) over custom drawing. Never style a one-off view inside a
  feature: add or extend a component.
- **Never block the frontmost app.** The wheel is a non-activating panel; reading and writing
  the selection must not steal focus. Restore the user's clipboard whenever we borrow it.
- **Privacy.** Selected text leaves the Mac only to run an AI action the user triggered. Never
  log selected text or model output; log ids, durations and outcomes.
- **Secrets** (the user's API keys) live in the Keychain only, on this Mac only. Never put an
  API key in logs, preferences, exports or the repository.
- **Models are never in the app.** They come from the provider's own list.
- **No Spokes server, no analytics.** The app talks only to the user's AI provider and, for
  updates, to GitHub.
- **Signing team.** The app is signed only with the team in `app/Config/Local.xcconfig`
  (`SPOKES_TEAM_ID`, git-ignored). Never set a team in Xcode's Signing & Capabilities, in
  `project.yml` or on the command line, and never use another identity found on the machine:
  the build fails on any team mismatch (`app/Scripts/verify-signing-team.sh`). Contributors
  without a team build with the local certificate (`make dev-cert`) or ad hoc.

## Checks

```bash
make check     # swift-format lint + build the app
make test      # swift test on every package
```

## Releases (context, not an agent action)

`make release VERSION=x.y.z` writes the notes and tags; the tag's workflow signs with Developer
ID, notarises and publishes a draft GitHub Release (docs/releasing.md). Signing credentials
live in the `release` environment's secrets, never in the repository. Commit and pull request
titles follow Conventional Commits: the release notes are generated from them.
