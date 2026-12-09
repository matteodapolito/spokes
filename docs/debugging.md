# Debugging

## Running a local build

```sh
make dev-cert   # once: a local signing identity, so permissions survive rebuilds
make dev        # build, open the app and stream its logs; Ctrl-C quits it
```

Without `make dev-cert` the app is signed ad hoc and macOS treats every build as a new app:
run `make reset-permissions` and grant Accessibility again.

## Logs

Spokes logs through the unified logging system, subsystem `app.getspokes.mac`, one category
per area (`triggers`, `wheel`, `text`, `actions`, `network`, `ai`, `voice`, `configuration`).

```sh
log stream --level info --predicate 'subsystem == "app.getspokes.mac"'
log show --last 10m --info --predicate 'subsystem == "app.getspokes.mac" AND category == "text"'
```

Logs never contain the selected text, dictation, model output or API keys: only ids,
durations and outcomes. Keep it that way in new code.

## Configuration

Actions and profiles live in `~/Library/Application Support/Spokes/` as JSON. Quit Spokes and
delete that folder to start over; the AI key stays in the Keychain until you remove it in
Settings.
