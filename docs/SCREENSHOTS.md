# Screenshots (macOS)

Real captures of the running app, not mockups: `scripts/screenshots.sh` starts the app once per screen with
`ALONDRA1_FIXTURES=1` and the app writes its own window content (SwiftUI/AppKit view tree plus WKWebView snapshots of
the notes editor) as a lossless PNG at the display's backing scale. No screen-recording permission is involved.

- **Data:** synthetic fixtures only (`Alondra1UI/Fixtures.swift`): invented tasks, notes, events and contacts with
  `example.com` addresses; no real data, no credentials, no debug overlays or error banners.
- **Clock and locale:** Monday 2026-11-23 10:00 in Europe/Berlin, Monday-first weeks, 24-hour time, system locale of
  the machine that generated them (English).
- **Resolution:** window content 1440 × 862 pt on a Retina display → 2880 × 1724 px. The native window buttons are not
  part of the window content and so are not in the images.
- **Files:** `docs/screenshots/macos/{light,dark}/<screen>.png`; index with screen, theme, resolution, device, build
  commit and intended use: [screenshots/macos/INDEX.md](screenshots/macos/INDEX.md).

Regenerate:

```sh
scripts/screenshots.sh     # needs a logged-in macOS session; each shot shows a window for a few seconds
```

Screens: My Day, Planned, a list, task detail with attachment and tags, notes list, notes editor with table and
picture, calendar month, contacts, search, Mail (not available state), Settings → Account & Cloud (sign-in),
Settings → Tags. Plan for me needs a signed-in DEV account and is not captured.

The landing repository (alondra1-www) is not modified; pick images from the index for landing use.
