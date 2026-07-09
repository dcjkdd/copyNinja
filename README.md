# copyNinja

copyNinja is a native macOS clipboard manager inspired by Ditto.

The first milestone focuses on a local-first workflow:

- Monitor clipboard changes while the app is running.
- Save text and image clips locally.
- Open a searchable history window from the menu bar.
- Copy or paste a selected history item back into the active app.
- Favorite, delete, and clear clip history.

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

The app is currently a Swift Package-based macOS prototype. A full Xcode project
and distributable `.app` bundle can be added once Xcode is installed.

To create a local ad-hoc signed universal `.app` bundle and zip it for sharing:

```sh
Scripts/make-app-bundle.zsh
```

The script builds both Apple Silicon (`arm64`) and Intel (`x86_64`) slices, then
writes:

- `.build/universal/debug/copyNinja.app`
- `.build/dist/copyNinja.zip`

The zip is suitable for small private testing on both Apple Silicon and Intel
Macs. Friends may still need to right-click the app and choose Open the first
time because ad-hoc signing is not the same as Apple Developer ID notarization.

## Notes

macOS requires Accessibility permission before an app can synthesize `Command+V`
into another app. Without that permission, copyNinja can still put a clip back on
the pasteboard; the automatic paste action may be blocked by the system.
