# AI providers

AI actions run on your own account with an AI provider. Your text goes straight from your Mac
to that provider; Spokes has no server in between.

Connect one during onboarding or in **Settings › AI**.

| Provider | Where to get a key |
|---|---|
| Anthropic | [console.anthropic.com](https://console.anthropic.com/settings/keys) |
| OpenAI | [platform.openai.com](https://platform.openai.com/api-keys) |
| Google Gemini | [aistudio.google.com](https://aistudio.google.com/apikey) |
| OpenRouter | [openrouter.ai](https://openrouter.ai/settings/keys) |
| Your AI server | Any OpenAI-compatible server, such as [Ollama](https://ollama.com) or [LM Studio](https://lmstudio.ai) |

1. Choose the provider and paste the key. **Test** checks it.
2. Pick a model. The list comes from the provider, so new models appear as soon as they ship.

A dedicated key with a monthly spending limit, set in the provider's console, is a good idea.
AI actions are short, so they cost little.

## Without a key

Run a model locally with Ollama or LM Studio and choose **Your AI server** with its address,
for example `http://localhost:11434/v1`. It's free, and your text never leaves the Mac.

Utility actions work without any AI.

## Subscriptions

Claude Pro, ChatGPT Plus and similar chat subscriptions can't be used: they don't include API
access.

## Your key

The key is stored in the macOS Keychain, on this Mac only, and sent only to its provider. See
[Privacy](privacy.md).
