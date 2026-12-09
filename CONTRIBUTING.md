# Contributing to Spokes

Thanks for helping. Spokes is maintained in spare time, so replies can take a few days.

**Spokes is issue-first.** Before you write code for a pull request, open an issue (or comment
on one), describe the change, and wait for it to be labelled `approved`. It saves your time:
a change agreed on first is a change that gets merged. Typo and documentation fixes can skip
this step.

## What Spokes is

A wheel of actions around the cursor, for the text you are writing, in any app. It is
opinionated: fast, native, quiet, and private by design. Changes that keep it that way are
welcome; changes that turn it into something else are not.

**Likely to be accepted**

- Bug fixes, with the cause explained
- Support for an app where reading or replacing the selection doesn't work
- New AI providers that fit the two existing wire formats
- Accessibility, performance and localisation improvements
- Documentation fixes

**Likely to be declined**

- Features outside the wheel and its actions, such as a chat window or a clipboard manager
- Anything that sends text, usage or identifiers anywhere other than the provider the user
  chose, including analytics
- New settings for what a sensible default can cover
- Pull requests that bundle unrelated changes
- Visual changes without a prior discussion

## Before you start

- **Bugs**: open an issue with the bug template. Say which app you were in, which gesture you
  used, and what happened. Logs help: `log show --last 5m --info --predicate 'subsystem ==
  "app.getspokes.mac"'`. They never contain your text or your key, but read them before you
  paste them.
- **Features**: open an issue with the feature template and make your case.
- **Security**: don't open a public issue. See [SECURITY.md](SECURITY.md).

## Making a change

1. Read [AGENTS.md](AGENTS.md): the rules every change follows (modules, concurrency, privacy,
   localisation).
2. Fork the repository and create a branch, e.g. `fix/paste-in-electron-apps`.
3. `make install`, `make dev-cert`, then `make dev` to run your build. See
   [docs/debugging.md](docs/debugging.md).
4. Keep the change focused. Add or update tests in `app/Packages/SpokesKit/Tests`.
5. New UI text goes in `app/Spokes/Resources/Localizable.xcstrings`, in English and Italian.
6. Run `make check` and `make test`; CI runs the same.
7. Open a pull request against `main` with `Fixes #<issue>` in the description, and before and
   after screenshots for anything visible.

## Pull request titles

Pull requests are squash-merged, and the title becomes the commit on `main`. The release notes
are generated from those commits, so the title follows
[Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/) and a check enforces it:

```
feat(wheel): open on the display under the cursor
fix(text): restore the clipboard after a failed paste
docs: explain the three finger tap
```

`feat`, `fix`, `perf` and `revert` appear in the release notes; `refactor`, `test`, `docs`,
`build`, `ci` and `chore` don't. Write the subject for someone who uses Spokes: what changed for
them, in lowercase and without a full stop. Add `!` after the type for a breaking change.

## Maintainers

[@matteodapolito](https://github.com/matteodapolito) is the maintainer. Every pull request
needs the maintainer's approval and a green CI before it is merged, and only the maintainer
tags releases. Workflows on a first pull request wait for the maintainer to start them.

## License

By contributing you agree that your work is released under the [MIT License](LICENSE). Never
commit an API key, `app/Config/Local.xcconfig`, or a signing team.

Everyone taking part follows the [code of conduct](CODE_OF_CONDUCT.md).
