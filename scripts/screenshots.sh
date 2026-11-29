#!/bin/sh
# Regenerates the macOS screenshots in docs/screenshots/macos/{light,dark}/ from the running app with synthetic
# fixtures (ALONDRA1_FIXTURES=1: fixed clock Monday 2026-11-23 10:00 Europe/Berlin, temporary data, in-memory secrets).
# The app captures its own window content (view tree + WKWebView snapshots) at the display's backing scale, so no
# screen-recording permission is needed. Window content size 1440x862 pt -> 2880x1724 px on a Retina (2x) display.
# Usage: scripts/screenshots.sh            Requires a logged-in macOS session (a window is shown briefly per shot).
set -eu
cd "$(dirname "$0")/.."
swift build -c debug --product Alondra1Mac >/dev/null
BIN="$(swift build -c debug --show-bin-path)/Alondra1Mac"
OUT=docs/screenshots/macos
shot() { # theme name module select [settings]
  mkdir -p "$OUT/$1"
  env ALONDRA1_FIXTURES=1 ALONDRA1_THEME="$1" ALONDRA1_MODULE="$3" ALONDRA1_SELECT="${4:-}" ALONDRA1_SETTINGS="${5:-}" \
      ALONDRA1_SIZE=1440x900 ALONDRA1_SCREENSHOT="$PWD/$OUT/$1/$2.png" "$BIN" >/dev/null 2>&1
  [ -s "$OUT/$1/$2.png" ] || { echo "missing $OUT/$1/$2.png" >&2; exit 1; }
  echo "$OUT/$1/$2.png"
}
for theme in light dark; do
  shot $theme my-day todo "My Day"
  shot $theme planned todo "Planned"
  shot $theme list-launch todo "Close the books"
  shot $theme task-detail-attachment-tags todo "Send the workshop agenda"
  shot $theme notes-editor-table-picture notes "Weekend in Lyon"
  shot $theme notes-list notes ""
  shot $theme calendar-month calendar ""
  shot $theme contacts contacts ""
  shot $theme search todo "search:pass"
  shot $theme mail-unavailable mail ""
  shot $theme settings-account-sign-in todo "" account
  shot $theme settings-tags todo "" tags
done
scripts/screenshot-index.sh
