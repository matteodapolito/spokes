# Releasing

Spokes follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html). A release is a
signed, notarised DMG attached to a GitHub Release, with notes that come from the commits.

## How the notes are made

Every commit on `main` is a squash-merged pull request whose title follows Conventional
Commits ([CONTRIBUTING.md](../CONTRIBUTING.md#pull-request-titles)). [git-cliff](https://git-cliff.org)
groups the `feat`, `fix`, `perf` and `revert` commits since the last release under Keep a
Changelog's headings, with a link to each pull request and its author when it isn't the
maintainer ([cliff.toml](../cliff.toml)).

A GitHub Release has:

1. The version's section of [CHANGELOG.md](../CHANGELOG.md). For a pre-release, the notes
   generated from the commits.
2. **Changelog**: the Full Changelog link comparing with the previous tag, and every commit
   with its short hash.

Entries written by hand under `## [Unreleased]` take the place of the generated ones, for when
a release deserves better words than its commits.

## Cutting a release

```sh
make release VERSION=1.2.0          # a release
make release VERSION=1.2.0-beta.1   # a pre-release
```

On an up-to-date `main` with a clean working tree, [scripts/release.sh](../scripts/release.sh):

1. Sets `MARKETING_VERSION` in `app/project.yml`. A beta carries the version it leads to,
   since macOS versions are numbers only. The build number is the commit count, so it only
   grows.
2. For a release, turns `[Unreleased]` into `## [1.2.0] - <date>`, generating the notes when
   that section is empty, updates the compare links, and opens the changelog in `$EDITOR` for
   a last read.
3. Commits `chore(release): 1.2.0` and creates the annotated tag `v1.2.0`.

Then publish it:

```sh
git push --atomic origin main v1.2.0
```

The tag starts [release.yml](../.github/workflows/release.yml): it archives the app, exports
it with Developer ID, packs a signed DMG, notarises and staples it, writes the notes and
creates a **draft** release, marked as a pre-release for a beta. Download the DMG, open it on
a clean Mac, then publish the draft.

Publishing it runs [appcast.yml](../.github/workflows/appcast.yml), which rebuilds the update
feed from the published releases and deploys it to
`https://matteodapolito.github.io/spokes/appcast.xml`: installed copies of Spokes see the
update within a day. A pre-release is offered only to users who turned on beta versions.
Editing a published release's notes updates the feed too; deleting a release, or turning it
back into a draft, takes it out.

## Test builds

To try a branch as a signed, notarised app without releasing it, run the **Test build**
workflow from the Actions tab, or:

```sh
gh workflow run test-build.yml -f ref=<branch-or-sha>
```

It builds `<version>-test.<short sha>` and attaches the DMG to the workflow run for 14 days. It
never tags or creates a release.

## The changelog on the website

The website reads the published releases from the GitHub API, so it updates when a release is
published, with nothing to deploy:

```
GET https://api.github.com/repos/matteodapolito/spokes/releases
```

Each release has `tag_name`, `name`, `published_at`, `prerelease`, `html_url` and `body` (the
notes, in Markdown). Drafts are not listed. Fetch it at build time with revalidation, or from
the browser: unauthenticated requests are limited to 60 an hour per IP.

## One-time setup

In the repository's **Settings › Environments**, the `release` environment runs only for `v*`
tags and for test builds started from `main`. Add these secrets to it:

| Secret | What it is |
|---|---|
| `SPOKES_TEAM_ID` | The Apple Developer team id that signs Spokes |
| `DEVELOPER_ID_CERTIFICATE_P12` | The "Developer ID Application" certificate and its private key, exported from Keychain Access as .p12, base64-encoded (`base64 -i cert.p12 \| pbcopy`) |
| `DEVELOPER_ID_CERTIFICATE_PASSWORD` | The password chosen when exporting the .p12 |
| `NOTARY_API_KEY_P8` | The contents of an App Store Connect API key (.p8) with the Developer role |
| `NOTARY_API_KEY_ID` | That key's id |
| `NOTARY_API_ISSUER_ID` | The issuer id shown above the keys in App Store Connect |
| `SPARKLE_PRIVATE_KEY` | The update signing key (below) |

### Update signing

Sparkle installs only updates signed with the EdDSA key whose public half is built into the
app. Create the key once, on your Mac:

```sh
make update-key
```

It stores the private key in your login keychain and prints the public key: put that in
`SPARKLE_PUBLIC_KEY` in `app/project.yml`. Then export the private key and add the file's
contents as the `SPARKLE_PRIVATE_KEY` secret:

```sh
app/Packages/SpokesKit/.build/artifacts/sparkle/Sparkle/bin/generate_keys -x sparkle-private-key
```

Delete the exported file afterwards, and back up the key: without it, existing installs can't
verify new updates. Never commit either file.

GitHub Pages is set to deploy from GitHub Actions, and its `github-pages` environment allows
`main` and `v*` tags.

The build also runs on the release Mac, with the same environment variables (including
`SPARKLE_PRIVATE_KEY_PATH`) and a `Local.xcconfig` that sets `SPOKES_TEAM_ID`:
`app/Scripts/release.sh 1.2.0`.
