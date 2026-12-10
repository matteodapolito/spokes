# Privacy

What Spokes does with your text, your voice and your key.

Your key stays in your Mac's Keychain. Your text goes straight from your Mac to the AI provider
you chose. Spokes has no server, so nobody else can read it.

## Your API key
- Stored in the macOS Keychain as a generic password, readable only while the Mac is unlocked,
  on this Mac only: never synced through iCloud Keychain (`WhenUnlockedThisDeviceOnly`, not
  synchronizable).
- One key per provider. Settings shows it masked (`sk-ant-…a3F9`), with **Test** and
  **Remove**. Removing it deletes the Keychain item.
- Never written to preferences, configuration files or logs.
- Sent only to its provider, over HTTPS, in the provider's own authentication header.
- Onboarding recommends a dedicated key with a monthly spending limit, set in the provider's
  console.

## Your text
- Read only when you open the wheel, and only the selection.
- Sent only when you run an AI action, and only to the provider you chose.
- Never stored and never logged. Logs hold action ids, durations and outcomes.

## Your voice
- The microphone is on only while a voice action is listening, and macOS asks for access the
  first time.
- Speech is transcribed on this Mac by Apple's on-device speech recognition. Audio is never
  sent anywhere and never stored.
- The transcript is treated like a selection: sent only to the provider you chose, never
  stored or logged.

## Every host Spokes contacts
| Host | When | What it receives |
|---|---|---|
| Your AI provider (`api.anthropic.com`, `api.openai.com`, `generativelanguage.googleapis.com`, `openrouter.ai`, or your custom URL) | When you run an AI action, test the key or load the model list | Your key, the selected text, the action's instruction, the app name and window title |
| Apple (through macOS) | The first time you dictate in a language | A request for that language's speech model; no audio |
| GitHub (`matteodapolito.github.io`, `github.com`) | Once a day, and when you check for updates; then to download an update | A request for the update feed; no information about your Mac |

**Settings › AI** lists the same hosts, so you can check them with a firewall like Little Snitch
or LuLu.

## What we keep
Nothing. Spokes has no server and no account. The source code is public, so you can check
every line above.
