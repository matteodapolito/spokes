#!/bin/sh
# Prepares a release on main: sets the version, writes the release notes into CHANGELOG.md,
# commits and tags. Pushing the tag starts .github/workflows/release.yml.
#
#   scripts/release.sh 1.2.0          a release
#   scripts/release.sh 1.2.0-beta.1   a pre-release
#
# A release turns the "Unreleased" section of CHANGELOG.md into its own section; when that
# section is empty, git-cliff writes it from the commits since the last release. The editor
# opens on the result before anything is committed. Pre-releases leave the changelog alone:
# the workflow writes their notes from the commits.
set -eu

version="${1:?usage: scripts/release.sh <version>, e.g. 1.2.0 or 1.2.0-beta.1}"
tag="v$version"
cd "$(dirname "$0")/.."

if ! printf '%s' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+(-beta\.[0-9]+)?$'; then
    echo "error: $version is not x.y.z or x.y.z-beta.n" >&2
    exit 1
fi
base="${version%%-*}"

command -v git-cliff >/dev/null || { echo "error: git-cliff is missing; run make install." >&2; exit 1; }
[ "$(git branch --show-current)" = main ] || { echo "error: release from main." >&2; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "error: the working tree has changes." >&2; exit 1; }
git fetch --quiet --tags origin main
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || {
    echo "error: main is not in sync with origin/main." >&2
    exit 1
}
if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
    echo "error: $tag already exists." >&2
    exit 1
fi

# CFBundleShortVersionString takes numbers only, so a beta carries the version it leads to.
# The build number is set at build time from the commit count.
sed -i '' -E "s/^( *MARKETING_VERSION: )\"[^\"]*\"/\1\"$base\"/" app/project.yml

if [ "$version" = "$base" ]; then
    notes="$(mktemp -t spokes-notes)"
    trap 'rm -f "$notes"' EXIT
    # The token lets git-cliff link each entry to its pull request.
    GITHUB_TOKEN="${GITHUB_TOKEN:-$(gh auth token 2>/dev/null || true)}" \
        git-cliff --unreleased --tag "$tag" --strip all | sed '1d' >"$notes"
    python3 scripts/changelog.py "$version" "$(date +%Y-%m-%d)" "$notes"
    "${EDITOR:-vi}" CHANGELOG.md
fi

git add app/project.yml CHANGELOG.md
git diff --cached --quiet || git commit --quiet -m "chore(release): $version"
git tag -a "$tag" -m "Spokes $version"

echo
echo "Ready: $tag. Check it with \`git show\`, then publish it:"
echo
echo "    git push --atomic origin main $tag"
