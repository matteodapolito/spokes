# Spokes

[![CI](https://github.com/matteodapolito/spokes/actions/workflows/ci.yml/badge.svg)](https://github.com/matteodapolito/spokes/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![macOS 26](https://img.shields.io/badge/macOS-26-black?logo=apple)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)

A wheel of actions around your cursor, for macOS.

Select some text, force click, and flick toward a spoke: Spokes polishes it in the tone the app
needs, translates it, shortens it, or turns your notes into an email, right where you are.
Nothing to copy, no chatbot tab.

<!-- A GIF of the wheel goes here before the first release. -->

## Installation

Download the latest DMG from the [releases page](https://github.com/matteodapolito/spokes/releases/latest),
open it, and drag Spokes to your Applications folder. Requires macOS 26 (Tahoe).

On first launch Spokes asks for Accessibility access, to notice the gesture, read the text you
select and paste the result. To use AI actions, connect your own key or a local model.

## Features

- **[Triggers](docs/triggers.md).** Force click, a three or four finger tap, a three finger
  click, ⌥ click, or a keyboard shortcut.
- **[Built-in actions](docs/actions.md).** Polish, Translate, Fix, Shorten, Reply, Email and
  Dictate.
- **[Your own actions](docs/actions.md#your-own-actions).** AI instructions in your own words,
  links, Shortcuts, snippets and scripts.
- **[Profiles](docs/profiles.md).** A tone, a language and a wheel for each app: casual in
  Slack, formal in Mail.
- **[Voice](docs/actions.md#voice).** Dictate and get clean text back. Speech is transcribed on
  your Mac.
- **[Your own AI](docs/ai-providers.md).** Anthropic, OpenAI, Google Gemini, OpenRouter, or a
  local model with Ollama or LM Studio. The model list comes from the provider.
- **[Private by design](docs/privacy.md).** Your text goes straight to the provider you chose,
  your key stays in the Keychain, and Spokes has no server.
- **[Automatic updates](docs/updates.md).** Signed, notarised updates, with an optional beta
  channel.
- **Languages.** English and Italian.

## Documentation

How everything works is in [docs/](docs/README.md).

## License

[MIT](LICENSE). The Spokes name and logo are not covered by the license; see
[TRADEMARK.md](TRADEMARK.md).

Contributions are welcome: read [CONTRIBUTING.md](CONTRIBUTING.md) first. Everyone taking part
follows the [code of conduct](CODE_OF_CONDUCT.md).

---

<details>
<summary><strong>Build from source</strong></summary>

Requires macOS 26, Xcode 26 and Homebrew.

```sh
make install    # once: XcodeGen and git-cliff
make dev-cert   # once: a local signing identity, so permissions survive rebuilds
make dev        # build, open the app and stream its logs; Ctrl-C quits it
make check      # lint and build
make test       # run the tests
```

The Xcode project is generated from `app/project.yml`: edit that, not the project. See
[debugging](docs/debugging.md) for logs and permissions.

[AGENTS.md](AGENTS.md) has the conventions every change follows. To learn the code, read the
[architecture overview](docs/architecture.md). [CONTRIBUTING.md](CONTRIBUTING.md) explains how
to send a change.

</details>

<details>
<summary><strong>Releasing</strong></summary>

`make release VERSION=1.2.0` writes the release notes into the changelog from the commits since
the last release, then tags it. Pushing the tag builds, signs, notarises and publishes the
release.

- A plain tag (`v1.2.0`) is a normal release.
- A pre-release tag (`v1.2.0-beta.1`) is published as a pre-release.

The **Test build** workflow builds the same signed DMG from any branch, without releasing it.
The steps and the one-time setup are in [docs/releasing.md](docs/releasing.md).

</details>
