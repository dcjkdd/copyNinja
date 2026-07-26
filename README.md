# copyNinja

copyNinja is a native macOS clipboard manager inspired by Ditto.

The first milestone focuses on a local-first workflow:

- Monitor clipboard changes while the app is running.
- Save text and image clips locally.
- Open a searchable history window from the menu bar.
- Copy or paste a selected history item back into the active app.
- Favorite, delete, and clear clip history.
- Open a mouse-positioned quick panel with `Option-Command-V`.
- Use Return to preserve captured RTF/HTML formatting, Option-Return for plain
  text, and Control-Return for configurable transformed paste.
- Search across case, width, kana, and whitespace differences.

Clipboard entries marked concealed, transient, or auto-generated are ignored
before copyNinja reads their contents. copyNinja also skips its own pasteboard
writes so copy/paste actions do not create duplicate history entries.

## Storage

copyNinja stores clipboard history in a local SQLite database:

```text
~/Library/Application Support/copyNinja/clips.sqlite3
```

Default retention settings:

- Keep up to 500 non-favorite clips.
- Delete non-favorite clips older than 5 days.
- Keep non-favorite storage under 500 MB.
- Favorite clips are kept during automatic cleanup.

Older JSON history from early prototypes is migrated automatically on first
launch.

## Run

```sh
swift run CopyNinja
```

Run the repository's clipboard safety, search, rich/plain-text, database
migration, and transformation checks with:

```sh
Scripts/run-tests.zsh
```

The app is currently a Swift Package-based macOS prototype. A full Xcode project
and distributable `.app` bundle can be added once Xcode is installed.

To create a local ad-hoc signed universal `.app` bundle and zip it for sharing:

```sh
Scripts/make-app-bundle.zsh
```

The script builds both Apple Silicon (`arm64`) and Intel (`x86_64`) slices, then
generates the macOS icon from `Assets/copyNinja-AppIcon.png`, and writes:

- `.build/universal/debug/copyNinja.app`
- `.build/dist/copyNinja.zip`
- `.build/dist/copyNinja-universal.zip`
- `.build/dist/copyNinja-intel.zip`

The zip is suitable for small private testing on both Apple Silicon and Intel
Macs. Friends may still need to right-click the app and choose Open the first
time because ad-hoc signing is not the same as Apple Developer ID notarization.
For Intel-only testers, send `.build/dist/copyNinja-intel.zip`.

If macOS still blocks the app, unzip it, drag `copyNinja.app` to
`/Applications`, then Control-click the app and choose Open. If macOS says the
app is damaged, remove the download quarantine flag and open it again:

```sh
xattr -dr com.apple.quarantine /Applications/copyNinja.app
```

## Notes

macOS requires Accessibility permission before an app can synthesize `Command+V`
into another app. Without that permission, copyNinja can still put a clip back on
the pasteboard; the automatic paste action may be blocked by the system.
