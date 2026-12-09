# Contributing to Spokes

Thanks for helping. Spokes is maintained in spare time, so replies can take a few days.

## Before you start

- **Bugs**: open an issue with the bug template. Say which app you were in, which gesture you
  used, and what happened. Logs help: `log show --last 5m --info --predicate 'subsystem ==
  "app.getspokes.mac"'`. They never contain your text or your key, but read them before you
  paste them.
- **Features**: open an issue first, so we agree on the idea before you write code.
- **Security**: don't open a public issue. Use GitHub's private vulnerability reporting on this
  repository (Security › Report a vulnerability).

## Making a change

1. Read [AGENTS.md](AGENTS.md): the rules every change follows (modules, concurrency, privacy,
   localisation).
2. `make install`, `make dev-cert`, then `make dev` to run your build.
3. Keep the change focused. Add or update tests in `app/Packages/SpokesKit/Tests`.
4. New UI text goes in `app/Spokes/Resources/Localizable.xcstrings`, in English and Italian.
5. Run `make check` and `make test`; CI runs the same.
6. Open a pull request that says what changed and why, with a screenshot for UI changes.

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

Never commit an API key, `app/Config/Local.xcconfig`, or a signing team. By contributing you
agree that your work is released under the [MIT License](LICENSE).
