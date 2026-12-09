"""Moves the "Unreleased" section of CHANGELOG.md under a new version heading.

    python3 scripts/changelog.py <version> <date> <generated-notes-file>

The hand-written entries under "Unreleased" become the release's notes. When there are none,
the notes git-cliff generated from the commits are used instead. The link definitions at the
end of the file are updated to compare the new version with the previous one.
"""

import re
import sys

REPOSITORY = "https://github.com/matteodapolito/spokes"
HEADING = re.compile(r"^## \[(?P<name>[^\]]+)\]")
LINK = re.compile(r"^\[[^\]]+\]: ")


def release(text: str, version: str, date: str, generated: str) -> str:
    lines = text.rstrip("\n").split("\n")
    start = next((i for i, line in enumerate(lines) if line == "## [Unreleased]"), None)
    if start is None:
        sys.exit("error: CHANGELOG.md has no [Unreleased] section")
    end = next(
        (i for i in range(start + 1, len(lines)) if HEADING.match(lines[i]) or LINK.match(lines[i])),
        len(lines),
    )
    links_start = next((i for i in range(end, len(lines)) if LINK.match(lines[i])), len(lines))

    notes = "\n".join(lines[start + 1 : end]).strip() or generated.strip()
    if not notes:
        sys.exit("error: no release notes: [Unreleased] is empty and no commit is a feat or a fix")

    releases = "\n".join(lines[end:links_start]).strip()
    previous = next((m["name"] for line in lines[end:links_start] if (m := HEADING.match(line))), None)
    links = [line for line in lines[links_start:] if LINK.match(line) and not line.startswith("[Unreleased]:")]
    since = f"compare/v{previous}...v{version}" if previous else f"releases/tag/v{version}"
    links = [
        f"[Unreleased]: {REPOSITORY}/compare/v{version}...HEAD",
        f"[{version}]: {REPOSITORY}/{since}",
        *links,
    ]

    parts = [
        "\n".join(lines[:start]).rstrip(),
        "## [Unreleased]",
        f"## [{version}] - {date}\n\n{notes}",
        releases,
        "\n".join(links),
    ]
    return "\n\n".join(part for part in parts if part) + "\n"


if __name__ == "__main__":
    version, date, notes_path = sys.argv[1:]
    with open("CHANGELOG.md") as file:
        text = file.read()
    with open(notes_path) as file:
        generated = file.read()
    with open("CHANGELOG.md", "w") as file:
        file.write(release(text, version, date, generated))
