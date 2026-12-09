# Actions

Each spoke on the wheel runs an action. Manage them in **Settings › Actions**: turn an action
on or off for the wheel, edit it, or create your own. The wheel holds up to eight.

## Built-in actions

| Action | What it does | Works on |
|---|---|---|
| **Polish** | Clearer and better laid out, same meaning and voice | Selected text |
| **Translate** | Into your profile's language, as a native speaker would write it | Selected text |
| **Fix** | Spelling and grammar only | Selected text |
| **Shorten** | About half as long | Selected text |
| **Reply** | A reply to the selected message | Selected text |
| **Email** | Notes into an email body, with your tone, length and sign-off | Selected text, or your voice |
| **Dictate** | What you say, as clean and well-formatted text | Your voice |

Every AI action returns only the text: no preamble, no subject line, no headings. It keeps the
language of your text unless the action asks for another, keeps it well laid out, and avoids
the habits of machine-written text, such as em dashes and stock openers.

## Setup questions

Some actions ask a few questions the first time you add them to the wheel or run them: the
tone, the length, the format, how to sign an email, or the language you speak. One question at
a time, each with a few choices and **Other…** for your own words. Change the answers later in
the action's editor.

## Voice

Dictate, and Email with nothing selected, listen to you. The wheel shows what it hears; press
Return or trigger the wheel again when you're done.

Speech is transcribed on your Mac. The first time you dictate in a language, macOS downloads
its speech model, which can take a moment. macOS asks for microphone access the first time.

## Your own actions

Click **New Action…** in **Settings › Actions**. An action is one of:

- **AI text**: instructions in your own words. Use `{{tone}}` and `{{language}}` to follow the
  profile of the app you are in. Choose what it **works on** (selected text, your voice, or
  either) and the **result** (replace, show it first, or copy).
- **Open a link**: `{{selection}}` in the link becomes the selected text, for example
  `https://www.google.com/search?q={{selection}}`.
- **Run a shortcut** from the Shortcuts app, with the selection as its input.
- **Paste a snippet** of text.
- **Run a script**, in the shell or AppleScript, with the selection as its input.
