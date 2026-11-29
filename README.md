<p align="center"><img src="docs/images/alondra1-logo-512.png" alt="Alondra1 logo" width="128"></p>

# Alondra1 for Mac (DEV)

[![ci](https://github.com/alondrauno/alondra1-mac/actions/workflows/ci.yml/badge.svg)](https://github.com/alondrauno/alondra1-mac/actions/workflows/ci.yml)

Native macOS client of Alondra1 with the layout of the Windows app: To-do, Notes (the shared rich editor), Calendar,
Contacts, Search, Tags, Settings and Plan for me, local first with optional Cloud Sync. **Development and test version
only**: no production deployment, no App Store.

![My Day](docs/screenshots/macos/dark/my-day.png)

| | |
| --- | --- |
| ![Notes](docs/screenshots/macos/light/notes-editor-table-picture.png) | ![Calendar](docs/screenshots/macos/dark/calendar-month.png) |

## Status

Implemented and tested: see [docs/FEATURE-MAP.md](docs/FEATURE-MAP.md) (parity with Windows and Android) and
[docs/DELIVERY-NOTES.md](docs/DELIVERY-NOTES.md) (evidence, gaps and blockers). Mail, mail rules and provider accounts
are not available on Apple yet (owner decision required).

## Quick start

```sh
swift build && swift run Alondra1Mac               # or: scripts/build-app.sh && open "build/Alondra1 Dev.app"
ALONDRA1_FIXTURES=1 swift run Alondra1Mac          # try it on synthetic data
cd Alondra1Kit && swift test                       # unit tests
```

Requirements: macOS 14+, Swift 6 toolchain (Command Line Tools are enough). Details: [docs/DEV-SETUP.md](docs/DEV-SETUP.md).

## Documentation

[Architecture](docs/ARCHITECTURE.md) · [Feature map](docs/FEATURE-MAP.md) · [UI design](docs/UI-DESIGN.md) ·
[Development setup](docs/DEV-SETUP.md) · [Testing](docs/TESTING.md) · [Delivery notes](docs/DELIVERY-NOTES.md) ·
[Screenshots](docs/SCREENSHOTS.md) · [Client requirements](docs/CLIENT-REQUIREMENTS.md)

## Shared code

`Alondra1Kit/` (core and shared SwiftUI) is the canonical copy and is mirrored unchanged into
[alondra1-iphone](https://github.com/alondrauno/alondra1-iphone) (`scripts/sync-kit.sh`).

## Related repositories

[alondra1-iphone](https://github.com/alondrauno/alondra1-iphone) · [alondra1-windows](https://github.com/alondrauno/alondra1-windows) (reference client) ·
[alondra1-android](https://github.com/alondrauno/alondra1-android) · [alondra1-backend](https://github.com/alondrauno/alondra1-backend) (API and contract) ·
[alondra1-www](https://github.com/alondrauno/alondra1-www)

## License

[MIT](LICENSE)
