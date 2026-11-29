# Development setup (Mac app)

Requirements: macOS 14 or later with the Xcode Command Line Tools (Swift 6.0+). Xcode is optional for the Mac app.

```sh
git clone git@github.com:alondrauno/alondra1-mac.git && cd alondra1-mac
swift build                          # debug build of the app and Alondra1Kit (fetches GRDB 7.5.0)
swift run Alondra1Mac                # run without bundling (resources load from the build folder)
scripts/build-app.sh                 # build/Alondra1 Dev.app (release, sandboxed, ad-hoc signed) and a zip
open "build/Alondra1 Dev.app"
```

Fixtures instead of your data: `ALONDRA1_FIXTURES=1 swift run Alondra1Mac` (synthetic data in a temporary folder,
fixed clock, in-memory secrets). Other launch variables: `ALONDRA1_THEME=light|dark`, `ALONDRA1_MODULE=todo|notes|…`,
`ALONDRA1_SELECT=<task or note title>`.

## Cloud (DEV only)

The app is fully usable without an account. Sign-in uses the signed DEV discovery (`config.alondra1.dev`, key
`dev-2026-1`) and is offered under Settings → Account & Cloud. To use a local backend instead:

```sh
ALONDRA1_API_BASE_URL=http://127.0.0.1:18080 swift run Alondra1Mac
```

Only loopback addresses and `*.alondra1.dev` API hosts are accepted. Codes from the devserver are in `<dir>/codes.json`.
Never put credentials in `.env` or the repository; tokens are stored in the login Keychain
(service `com.alondra1.mac.dev`). Local data: `~/Library/Containers/com.alondra1.mac.dev/Data/Library/Application
Support/Alondra1 Dev` (sandboxed build) or `~/Library/Application Support/Alondra1 Dev` (`swift run`).

## Shared package

`Alondra1Kit/` is the canonical copy. After changing it, mirror it into a sibling alondra1-iphone clone and commit
there too:

```sh
scripts/sync-kit.sh ../alondra1-iphone && scripts/kit-hash.sh
```

The notes editor bundle in `Alondra1Kit/Sources/Alondra1UI/Resources/notes-editor` comes from alondra1-backend
`contract/notes-editor` (same bytes as Android's copy; see its `manifest.json`). Contract fixtures in
`Alondra1Kit/Tests/Alondra1KitTests/Fixtures` are copies of alondra1-backend `contract/fixtures/todo-v1` and
alondra1-infra `discovery/tests/fixtures`.
