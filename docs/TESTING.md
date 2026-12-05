# Testing

## Unit tests (HeyGendaKit)

```sh
cd HeyGendaKit && swift test
```

Swift Testing (works with the Command Line Tools; XCTest is not needed). Suites: contract (golden todo-v1 fixture,
device-local fields, attachment merge cases, 32 discovery cases), tags (shared link-id vectors), recurrence and
completion, smart views, calendar (all-day across zones, DST), notes (titles, document text, merge, meeting notes,
picture checks), Cloud Sync client rules against an in-memory fake cloud (enable and merge, coalesced patch with
removed fields as null, create+delete sends nothing, conflict keeps both, pull never overwrites unsent edits, remote
changes and deletes, expired cursor, lost access, completion history, duplicate tags), account isolation, API client
(failover rules, token storage and refresh).

Last local run (2026-11-29, macOS 15.6, Swift 6.1.2): **35 passed, 0 failed**, 1 skipped (the integration suite below,
skipped when its environment is not set).

## End-to-end against the real backend

`DevServerIntegrationTests` signs in two devices of one disposable account (`…@example.invalid`) on the backend's own
devserver and checks convergence, conflicts, completion history, deletes and logout.

```sh
# in heygenda-backend (read-only use; build output outside the repository)
go build -o /tmp/devserver ./cmd/devserver
/tmp/devserver -addr 127.0.0.1:18080 -dir /tmp/a1dev -grant-paid -db-port 55433
# in HeyGendaKit
HEYGENDA_DEVSERVER_URL=http://127.0.0.1:18080 HEYGENDA_DEVSERVER_DIR=/tmp/a1dev swift test --filter DevServer
```

The devserver currently needs its planning ceilings set in code (see DELIVERY-NOTES, backend requests). Last run
2026-11-28: **passed** in 70.5 s (it waits 61 s between the two sign-ins because of the per-address rate limit).

## App checks

```sh
scripts/build-app.sh release          # build, sandbox entitlements, ad-hoc sign, verify, zip
scripts/check-environment.sh "build/Hey Genda Dev.app"   # DEV only: no production endpoints
scripts/screenshots.sh                # runs the app on fixtures for every screen and theme
```

The screenshot run doubles as a smoke test of every Mac screen on fixtures (each capture fails the script when the
image is missing). Manual checks done on the Mac build: module tabs and shortcuts, task create/complete/undo, detail
editing (steps, dates, repeat, reminders, list, tags, files), drag a task to a list, notes editor typing and saving,
calendar month/agenda, Settings pages.

## CI

`.github/workflows/ci.yml` on `macos-15`: kit tests, release app build with environment check (artifact
`macos-dev-build`), screenshot generation on the runner (artifact), Markdown links, gitleaks. The iPhone repository
additionally runs the kit tests on the iOS Simulator, XCUITests and the iPhone screenshot set.

## Not covered yet

Cross-client sync with the Android and Windows apps and with the DEV deployment (see DELIVERY-NOTES blockers),
XCUITest for the Mac (no Xcode locally; the Mac app is built with SwiftPM), ten mail accounts and mail rules (mail is
not available on Apple yet).
