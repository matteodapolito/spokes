"""Writes the Sparkle appcast from the published GitHub Releases.

    GITHUB_TOKEN=... python3 scripts/appcast.py owner/repo appcast.xml

Each release made by .github/workflows/release.yml carries Spokes-<version>.dmg and
Spokes-<version>.update.json (build number, EdDSA signature, length). Drafts and releases
without both are skipped. Pre-releases go on the "beta" channel, which only users who turned on
beta versions see. The release notes are rendered to HTML by GitHub, as on the release page.
"""

from __future__ import annotations

import json
import sys
import urllib.request
from email.utils import format_datetime
from datetime import datetime
from xml.sax.saxutils import escape, quoteattr

API = "https://api.github.com"
MAX_ITEMS = 20


def request(url: str, token: str, data: dict | None = None, accept: str = "application/vnd.github+json"):
    body = json.dumps(data).encode() if data is not None else None
    req = urllib.request.Request(url, data=body, method="POST" if body else "GET")
    req.add_header("Accept", accept)
    req.add_header("X-GitHub-Api-Version", "2022-11-28")
    req.add_header("User-Agent", "spokes-appcast")
    if token:
        req.add_header("Authorization", f"Bearer {token}")
    with urllib.request.urlopen(req, timeout=30) as response:
        return response.read()


def releases(repo: str, token: str) -> list[dict]:
    items = []
    for release in json.loads(request(f"{API}/repos/{repo}/releases?per_page=100", token)):
        if release["draft"]:
            continue
        version = release["tag_name"].removeprefix("v")
        assets = {asset["name"]: asset for asset in release["assets"]}
        dmg = assets.get(f"Spokes-{version}.dmg")
        metadata = assets.get(f"Spokes-{version}.update.json")
        if not dmg or not metadata:
            print(f"skipping {release['tag_name']}: no DMG or update metadata", file=sys.stderr)
            continue
        update = json.loads(request(metadata["url"], token, accept="application/octet-stream"))
        notes = request(
            f"{API}/markdown", token, {"text": release["body"] or "", "mode": "gfm", "context": repo},
            accept="text/html",
        ).decode()
        items.append({
            "version": version,
            "build": update["build"],
            "minimumSystemVersion": update["minimumSystemVersion"],
            "edSignature": update["edSignature"],
            "length": update["length"],
            "url": dmg["browser_download_url"],
            "page": release["html_url"],
            "published": release["published_at"],
            "prerelease": release["prerelease"],
            "notes": notes,
        })
        if len(items) == MAX_ITEMS:
            break
    return items


def appcast(items: list[dict], repo: str) -> str:
    entries = []
    for item in items:
        published = format_datetime(datetime.fromisoformat(item["published"].replace("Z", "+00:00")))
        channel = "\n      <sparkle:channel>beta</sparkle:channel>" if item["prerelease"] else ""
        notes = item["notes"].replace("]]>", "]]]]><![CDATA[>")
        entries.append(f"""    <item>
      <title>Spokes {escape(item["version"])}</title>
      <pubDate>{published}</pubDate>
      <link>{escape(item["page"])}</link>
      <sparkle:version>{escape(str(item["build"]))}</sparkle:version>
      <sparkle:shortVersionString>{escape(item["version"])}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>{escape(item["minimumSystemVersion"])}</sparkle:minimumSystemVersion>{channel}
      <description><![CDATA[{notes}]]></description>
      <enclosure url={quoteattr(item["url"])} length="{int(item["length"])}" type="application/octet-stream"
        sparkle:edSignature={quoteattr(item["edSignature"])}/>
    </item>""")
    body = "\n".join(entries)
    return f"""<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Spokes</title>
    <link>https://github.com/{repo}/releases</link>
    <description>Updates for Spokes.</description>
    <language>en</language>
{body}
  </channel>
</rss>
"""


if __name__ == "__main__":
    import os

    repo, path = sys.argv[1:]
    items = releases(repo, os.environ.get("GITHUB_TOKEN", ""))
    with open(path, "w") as file:
        file.write(appcast(items, repo))
    print(f"{path}: {len(items)} updates", file=sys.stderr)
