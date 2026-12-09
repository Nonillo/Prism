<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="Prism icon">
</p>

<h1 align="center">Prism</h1>

<p align="center">
  A beautiful menu bar clipboard manager for macOS, built with Liquid Glass.<br>
  Everything you copy, one <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd> away.
</p>

<p align="center">
  <a href="https://github.com/Nonillo/Prism/releases/latest"><b>Download the latest version</b></a> ·
  <a href="docs/INSTALL.md">Install guide</a> ·
  <a href="LICENSE">MIT License</a>
</p>

---

Prism is a native app (Swift 6 + SwiftUI + SwiftData) that lives in the menu bar. It keeps
your clipboard history and shows it in a compact menu next to the pointer, with instant
search, pinned items and snippets. No external dependencies.

## Features

- **Smart history**: plain text, rich text, links, images, files and hex colors
  (`#RRGGBB` / `#RGB`) with a color swatch. Remembers the source app.
- **No duplicates**: copying something that's already there moves it to the top.
- **Compact popup menu** next to the pointer: the last 10 items at hand
  (<kbd>⌘1</kbd>…<kbd>⌘0</kbd>) and the rest in collapsible "11 – 20", "21 – 30"… groups.
- **Floating preview** when you rest on an item (text, image, color, URL…).
- **Search**, substring and fuzzy (ignores accents and case), plus filters by type.
- **Pinned items** are never removed automatically.
- **Snippets** organized in folders.
- **Auto-paste** into the active app (with Accessibility access).
- **Privacy**: ignores password managers (1Password, Bitwarden, Keychain Access…) and
  content marked as concealed/transient (`org.nspasteboard.ConcealedType`, etc.).
  Everything is stored locally.
- **English and Spanish**, following the system language or chosen in Settings › General.
- Pause capture, configurable history limit, open at login, accent color.

## Installation

1. Download `Prism-x.y.z.dmg` from
   **[Releases](https://github.com/Nonillo/Prism/releases/latest)**.
2. Drag Prism to **Applications**.
3. The app isn't notarized by Apple: the first time, open it from
   **System Settings → Privacy & Security → "Open Anyway"**, or run
   `xattr -dr com.apple.quarantine /Applications/Prism.app`.
4. Grant **Accessibility** access for auto-paste.

Step-by-step instructions are in **[docs/INSTALL.md](docs/INSTALL.md)**.

Requires macOS 26 or later.

## Shortcuts

| Shortcut | Action |
|----------|--------|
| <kbd>⇧⌘V</kbd> | Open / close the menu (configurable in Settings › General) |
| Type | Search history and snippets |
| <kbd>↑</kbd> <kbd>↓</kbd> | Move between rows |
| <kbd>→</kbd> / <kbd>←</kbd> | Expand / collapse a group or folder |
| <kbd>↩</kbd> | Paste (or expand a group) |
| <kbd>⌘1</kbd> … <kbd>⌘9</kbd>, <kbd>⌘0</kbd> | Paste the item with that number |
| <kbd>⇥</kbd> | Jump to the next section (Pinned → History → Snippets) |
| <kbd>⌘P</kbd> | Pin / unpin |
| <kbd>⌘⌫</kbd> | Delete |
| <kbd>⌘←</kbd> <kbd>⌘→</kbd> | Switch filter |
| <kbd>⌘,</kbd> | Settings |
| <kbd>esc</kbd> | Clear the search or close |

From the menu bar icon: the 10 most recent items (keys <kbd>1</kbd>…<kbd>0</kbd>),
Settings, Pause Capture, Clear History and Quit.

## Building from source

Requirements: Xcode 26+ (macOS 26 SDK, Swift 6.2+). Tested with Xcode 27.2 / Swift 6.4.

```bash
git clone https://github.com/Nonillo/Prism.git
cd Prism
./build.sh          # builds dist/Prism.app
./build.sh run      # builds and opens the app
./build.sh clean    # removes .build and dist
```

`build.sh` builds with `swift build -c release`, assembles `Prism.app` (`LSUIElement`, no
Dock icon), injects the version from `VERSION`, compiles the localizations, generates the
icon with CoreGraphics and signs the app.

### Stable signing (recommended)

With ad-hoc signing every build gets a different signature and macOS forgets the
Accessibility permission. Create a local self-signed certificate once:

```bash
./scripts/create-signing-cert.sh
```

`build.sh` picks it up automatically ("Prism Local Signing", with hardened runtime). The
designated requirement becomes `identifier "dev.local.prism" and certificate root = H"…"`,
which doesn't change between builds. If `codesign` can't access the key, run this once (it
asks for your Mac password):

```bash
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -D "Prism Local Signing" -t private ~/Library/Keychains/login.keychain-db
```

`build.sh` variables: `PRISM_SIGN_IDENTITY`, `PRISM_SIGNING_KEYCHAIN` (a specific
keychain), `PRISM_ALLOW_ADHOC=1` (allow ad-hoc if the identity fails) and
`PRISM_UPDATE_FEED_URL`.

## Localization

English is the development language. Strings live in the
[`Resources/Localizable.xcstrings`](Resources/Localizable.xcstrings) string catalog, which
holds the Spanish (`es`) translation, including plural forms. `build.sh` compiles it into
`Contents/Resources/{en,es}.lproj` with `xcstringstool`.

- SwiftUI literals (`Text("…")`, `Button("…")`) are localized automatically; use
  `String(localized:)` for AppKit and computed strings.
- `./scripts/check-localizations.sh` extracts every string the compiler sees and fails if
  one is missing from the catalog or lacks a Spanish translation. CI runs it on every push.
- After adding strings, run `./scripts/check-localizations.sh --write` to add the new keys
  to the catalog, then fill in the `es` values.

The in-app language picker (Settings › General › Language: System / English / Español)
stores `AppleLanguages` in Prism's own defaults domain (or removes it for System) and
relaunches the app.

## Publishing a release

1. Bump `VERSION` (`VERSION=` → CFBundleShortVersionString, `BUILD=` →
   CFBundleVersion) and commit.
2. Create and push the tag, which must match `VERSION`:

   ```bash
   git tag v1.0.0
   git push origin v1.0.0
   ```

3. The [`release.yml`](.github/workflows/release.yml) workflow builds on a macOS runner,
   signs with the certificate stored in the `SIGNING_CERT_P12_BASE64` and
   `SIGNING_CERT_PASSWORD` secrets (temporary keychain), runs `./release.sh` and publishes
   the DMG, the ZIP and `SHA256SUMS` to Releases with generated notes. If the secrets are
   missing, it signs ad-hoc and warns about it.

To export the certificate and set up the secrets: `./scripts/export-signing-cert.sh`
(saves the `.p12` outside the repository and prints the `gh secret set` commands).

You can also build everything locally with `./release.sh`, which leaves in `dist/`:

| File | Contents |
|------|----------|
| `Prism-<version>.dmg` | App + Applications shortcut + `README.txt`, with a "Drag to Applications" background. If Finder can't be automated, you get a valid DMG without the layout. |
| `Prism-<version>.zip` | The app compressed with `ditto` (keeps the signature). |
| `SHA256SUMS` | SHA-256 checksums of the DMG and the ZIP. |
| `README.txt`, `INSTALL.md` | Installation instructions. |

## Updates

In **Settings › About › Check for Updates**, Prism queries `PrismUpdateFeedURL` (by default
`https://api.github.com/repos/Nonillo/Prism/releases/latest`), compares versions and offers
to open the download (the release DMG, or its page). It never installs anything by itself.

The format is detected automatically. Besides the GitHub API response (`tag_name`,
`html_url`, `body`, `assets[].browser_download_url`), it accepts a custom JSON document you
can host on any static HTTPS host:

```json
{
  "version": "1.1.0",
  "url": "https://example.com/prism/Prism-1.1.0.dmg",
  "notes": "What's new in this version (optional)."
}
```

To use another feed: `PRISM_UPDATE_FEED_URL="https://example.com/prism/update.json" ./release.sh`
(an empty string hides the feature).

## Data and permissions

- History and snippets: `~/Library/Application Support/Prism/Prism.store`.
- **Accessibility**: only used to simulate <kbd>⌘V</kbd>. Without it, Prism copies the
  item and you paste it yourself. Settings › General shows the live status.
- **Open at login**: `SMAppService`; may require approval in
  System Settings › General › Login Items.

## Project layout

```
Prism/
├── Package.swift            # SPM, macOS 26, Swift 6 (MainActor default isolation)
├── VERSION                  # version and build number (single source of truth)
├── build.sh · release.sh    # build/sign · DMG + ZIP + SHA256SUMS
├── scripts/                 # signing certificate helpers, localization check
├── .github/workflows/       # CI and tag-triggered release
├── Resources/               # Info.plist, Localizable.xcstrings, README.txt template
├── Tools/                   # icon and DMG background generators
├── docs/                    # INSTALL.md, icon
└── Sources/Prism/
    ├── App/                 # main.swift, AppDelegate (menu bar, hotkey)
    ├── Models/              # ClipItem, Snippet/SnippetFolder (SwiftData), kinds and filters
    ├── Services/            # clipboard, storage, hotkey (Carbon), pasting, Accessibility,
    │                        # preferences, language, login item, updates
    ├── Utilities/           # hex colors, fuzzy search, relative time, icons
    └── Views/               # popup menu, preview, Settings, components
```

## License

[MIT](LICENSE) © Nonillo
