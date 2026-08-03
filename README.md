# Still Dock — installers

The macOS installer for [Still Dock](https://stilldock.com). **No source code lives here.**

## Download

Use **https://stilldock.com/download/mac**, not a link from this page.

That URL redirects to whatever the current release is, so it keeps working across every future
version. A direct GitHub asset link goes stale the moment a new build ships.

## What's here

| File | |
|---|---|
| `StillDock.dmg` | The app. Developer ID signed, notarized by Apple, stapled. macOS 13+. |
| `latest.json` | Version manifest. `stilldock.com/api/latest` reads it server-side. |

The `latest` tag is reused for every release, which is what makes the download URL stable.

## Why the redirect exists

GitHub sends no CORS header on release metadata, so a browser cannot read `latest.json` directly —
it fails silently and any page relying on it quietly serves stale text while appearing to work.
The redirect and the version check are both done server-side for that reason.
