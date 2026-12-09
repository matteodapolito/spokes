# Updates

Spokes updates itself with [Sparkle](https://sparkle-project.org).

## How it works

Once a day Spokes reads its update feed on GitHub. When there is a newer version, the menu bar
menu shows **Install Spokes x.y.z…**; choose it to see what's new and install. If Spokes finds
an update right after it starts, it shows the update window straight away.

Choose **Check for Updates…** in the menu bar menu to look now.

## Settings

In **Settings › General › Updates**:

- **Check for updates automatically**: on by default.
- **Download and install updates automatically**: Spokes installs updates in the background
  and the new version starts the next time Spokes opens.
- **Get beta versions**: new features a few weeks before a release. Betas can have rough
  edges. Turn it off to go back to releases: you'll get the next release that is newer than
  the beta you have.

## Security

Every update is signed with Developer ID and notarised by Apple, like the download on the
releases page. Sparkle also checks an EdDSA signature against the key built into Spokes before
it installs anything, so an update that wasn't signed by the release pipeline is refused.

## Privacy

The check downloads `matteodapolito.github.io/spokes/appcast.xml`, and an update is downloaded
from GitHub Releases. Spokes sends no information about your Mac with them. See
[Privacy](privacy.md).

Development builds never update themselves.
