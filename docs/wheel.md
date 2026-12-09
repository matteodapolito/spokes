# The wheel

The wheel is a ring of up to eight actions that opens centred on your cursor. It never takes
focus from the app you are in, so your selection stays where it is.

## Opening it

Use the [trigger](triggers.md) you chose during onboarding. With text selected, the wheel shows
the actions that work on text; with nothing selected, it shows the ones that don't need a
selection, such as [voice actions](actions.md#voice) and utility actions.

The spokes come from the [profile](profiles.md) of the app you are in.

## Choosing a spoke

- **Flick**: move toward a spoke and release.
- **Click** a spoke.
- **Press its number**, 1 to 8.

Press Escape, or move away from the wheel, to close it without running anything.

## Results

Each AI action has an output mode, set in its editor:

| Mode | What happens |
|---|---|
| **Replace** | The result replaces the selection. Spokes restores your clipboard afterwards. |
| **Show it first** | The result streams into the wheel, with Replace, Copy and Retry. |
| **Copy** | The result goes to the clipboard. |

If Spokes can't write into the app, it copies the result instead and tells you.
