<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="Prism icon">
</p>

<h1 align="center">Prism</h1>

<p align="center">
  <b>A beautiful menu bar clipboard manager for macOS, built with Liquid Glass.</b><br>
  Everything you copy, one <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd> away.
</p>

<p align="center">
  <a href="https://github.com/Nonillo/Prism/releases/latest"><img src="https://img.shields.io/badge/Download_for_macOS-6B5CF6?style=for-the-badge&logo=apple&logoColor=white" alt="Download for macOS" height="42"></a>
</p>

<p align="center">
  <a href="https://github.com/Nonillo/Prism/releases/latest"><img src="https://img.shields.io/github/v/release/Nonillo/Prism?color=6B5CF6&label=release" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-26%2B-2DD4BF?logo=apple&logoColor=white" alt="macOS 26 or later">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-FF6A3D" alt="MIT license"></a>
  <a href="https://github.com/Nonillo/Prism/actions/workflows/ci.yml"><img src="https://github.com/Nonillo/Prism/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
</p>

<p align="center">
  <img src="docs/images/hero.png" width="860" alt="The Prism popup with its clipboard history and a floating preview of a Swift snippet">
</p>

Prism is a native app (Swift 6 + SwiftUI + SwiftData) that lives in the menu bar. It keeps
your clipboard history and shows it in a compact menu next to the pointer, with instant
search, pinned items, snippets, a paste stack and quick actions. No external dependencies,
no accounts, no network except an optional update check. Everything stays on your Mac,
encrypted.

## Features

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>Your history, next to the pointer</h3>
      Text, rich text, links, images, files and colors, with the app they came from.
      The last ten items are a <kbd>⌘1</kbd>…<kbd>⌘0</kbd> away; rest on one for a
      floating preview. Light and dark, following your system.
    </td>
    <td width="50%" valign="top">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/images/popup-dark.png">
        <img src="docs/images/popup-light.png" width="400" alt="The Prism popup menu">
      </picture>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/images/search.gif" width="400" alt="Typing in the search field filters the history as you type">
    </td>
    <td width="50%" valign="top">
      <h3>Find anything as you type</h3>
      Substring and fuzzy search that ignores accents and case, across history and
      snippets, plus filters by type (text, images, links, colors, files, pinned).
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>Paste stack</h3>
      Press <kbd>⌃⇧C</kbd>, copy several things, then paste them one by one with
      <kbd>⌃⌘V</kbd>: perfect for filling forms. First copied, first pasted (or reversed).
      Your clipboard is restored after each paste, so normal <kbd>⌘C</kbd>/<kbd>⌘V</kbd> are
      never affected, and the stack lives in memory only.
    </td>
    <td width="50%" valign="top">
      <img src="docs/images/paste-stack-form.gif" width="430" alt="Copying four contact fields into the paste stack and pasting them into a form, one per field">
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/images/quick-actions-json.gif" width="430" alt="Pressing ⌘K on a JSON item and choosing Format JSON pastes it pretty-printed">
    </td>
    <td width="50%" valign="top">
      <h3>Quick actions with <kbd>⌘K</kbd></h3>
      Format or minify JSON, change case (UPPERCASE, camelCase, snake_case…), trim, join,
      sort or dedupe lines, count words, convert colors (HEX, <code>rgb()</code>,
      <code>hsl()</code>, SwiftUI), strip tracking parameters from URLs, Base64/URL
      encode and decode. The result is pasted (<kbd>⌥↩</kbd> copies it); the history item
      stays as it was.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>Secrets stay secret</h3>
      Tokens, API keys, private keys, JWTs, passwords and card numbers are detected,
      masked everywhere (<code>ghp_••••••a3f</code>) and deleted after a few minutes unless
      pinned. Password managers and concealed clipboard content are ignored entirely.
    </td>
    <td width="50%" valign="top">
      <img src="docs/images/sensitive.png" width="430" alt="A GitHub token in the history, masked in the list and in the preview">
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/images/shortcut-recorder.png" width="430" alt="Recording a new global shortcut in Settings › General">
    </td>
    <td width="50%" valign="top">
      <h3>Make it yours</h3>
      Record any global shortcut, choose how much history to keep, paste automatically or
      always as plain text, pick an accent color, exclude apps, organize snippets in
      folders, and use it in English or Spanish.
    </td>
  </tr>
</table>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/settings-general-dark.png">
    <img src="docs/images/settings-general-light.png" width="720" alt="Prism Settings, General pane">
  </picture>
</p>

<details>
<summary><b>All features</b></summary>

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
- **Paste as plain text** with <kbd>⌥↩</kbd> or <kbd>⌥</kbd>-click (or always, from Settings).
- **Paste stack** (<kbd>⌃⇧C</kbd>, then <kbd>⌃⌘V</kbd>), in order or reversed; stops when
  empty or idle.
- **Quick actions** (<kbd>⌘K</kbd> or right-click › Actions), including reveal in Finder for files.
- **Any global shortcut**, recorded in Settings › General.
- **Sensitive data detection** with masking and automatic deletion.
- **Encrypted at rest** with a key kept in your Keychain (see [Security and privacy](#security-and-privacy)).
- **Privacy**: ignores password managers (1Password, Bitwarden, Keychain Access…) and
  content marked as concealed/transient (`org.nspasteboard.ConcealedType`, etc.).
- **English and Spanish**, following the system language or chosen in Settings › General.
- Pause capture, configurable history limit, open at login, accent color.

</details>

## Shortcuts

| Shortcut | Action |
|----------|--------|
| <kbd>⇧⌘V</kbd> | Open / close the popup (record any shortcut in Settings › General) |
| <kbd>⌃⇧C</kbd> | Start / stop the paste stack (configurable) |
| <kbd>⌃⌘V</kbd> | Paste the next stack item (only while the stack is active; configurable) |
| Type | Search history and snippets |
| <kbd>↑</kbd> <kbd>↓</kbd> | Move between rows |
| <kbd>→</kbd> / <kbd>←</kbd> | Expand / collapse a group or folder |
| <kbd>↩</kbd> | Paste (or expand a group) |
| <kbd>⌥↩</kbd> / <kbd>⌥</kbd>-click | Paste as plain text |
| <kbd>⌘1</kbd> … <kbd>⌘9</kbd>, <kbd>⌘0</kbd> | Paste the item with that number |
| <kbd>⇥</kbd> | Jump to the next section (Pinned → History → Snippets) |
| <kbd>⌘K</kbd> | Quick actions for the selected item (<kbd>↩</kbd> paste, <kbd>⌥↩</kbd> copy) |
| <kbd>⌘P</kbd> | Pin / unpin |
| <kbd>⌘⌫</kbd> | Delete |
| <kbd>⌘←</kbd> <kbd>⌘→</kbd> | Switch filter |
| <kbd>⌘,</kbd> | Settings |
| <kbd>Esc</kbd> | Clear the search or close |

From the menu bar icon: the 10 most recent items (keys <kbd>1</kbd>…<kbd>0</kbd>; hold
<kbd>⌥</kbd> to paste as plain text), Settings, Pause Capture, Clear History and Quit.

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

## Security and privacy

- **Encryption at rest.** Clipboard contents (text, rich text, images, thumbnails, file
  paths, colors) and snippet titles and bodies are encrypted with AES-256-GCM (CryptoKit)
  before they reach the store. The 256-bit key is created on first launch and kept in
  your login Keychain as a generic password (service `dev.local.prism`, accessible after
  first unlock, this device only). It never leaves the Keychain except in memory.
- **What stays in clear**: metadata only. Dates, item kind, image size, byte size,
  source app, pin and sensitive flags, copy count, snippet folder names and a keyed
  HMAC-SHA256 of the content (used to avoid duplicates; it reveals nothing without the key).
- **Search** decrypts items into an in-memory cache; nothing decrypted is written to disk.
  About 200 items decrypt in ~3 ms.
- **Upgrading from 1.0.0** encrypts the existing plaintext history in place on first
  launch, then checkpoints and vacuums the SQLite store so the old plaintext pages are
  overwritten.
- **Sensitive data** (Settings › General › Privacy): GitHub/GitLab/Slack/Stripe/AWS/OpenAI/
  Anthropic tokens, private keys, JWTs, `password=`/`secret=` assignments and card numbers
  (Luhn-checked) are flagged, masked in the list, the preview and search, and deleted after
  1/5/15/60 minutes (default 5) unless pinned. Pinning one asks for confirmation.
- **Keychain access**: the item belongs to Prism's signature. Because Prism is self-signed
  (no Apple Team ID), macOS may ask once after an update whether the new build can use the
  key; choose *Always Allow*. If the key can't be read, Prism doesn't create a new one: it
  leaves the saved history untouched and keeps new copies in memory until it quits.
- **Testing without touching your data**: `PRISM_DATA_DIR` (store directory),
  `PRISM_KEYCHAIN_SERVICE` (Keychain service) and `PRISM_DEFAULTS_SUITE` (preferences)
  redirect everything to a scratch location.

### Data and permissions

- History and snippets: `~/Library/Application Support/Prism/Prism.store` (encrypted).
- **Accessibility**: only used to simulate <kbd>⌘V</kbd>. Without it, Prism copies the
  item and you paste it yourself. Settings › General shows the live status.
- **Open at login**: `SMAppService`; may require approval in
  System Settings › General › Login Items.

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

### Screenshots

The images in this README come from a demo build with fictional data. See
[docs/SCREENSHOTS.md](docs/SCREENSHOTS.md) to regenerate them with
`./scripts/make-screenshots.sh`.

<details>
<summary><b>Localization</b></summary>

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

</details>

<details>
<summary><b>Publishing a release</b></summary>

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

</details>

<details>
<summary><b>Updates</b></summary>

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

</details>

<details>
<summary><b>Project layout</b></summary>

```
Prism/
├── Package.swift            # SPM, macOS 26, Swift 6 (MainActor default isolation)
├── VERSION                  # version and build number (single source of truth)
├── build.sh · release.sh    # build/sign · DMG + ZIP + SHA256SUMS
├── scripts/                 # signing certificate helpers, localization check, screenshots
├── .github/workflows/       # CI and tag-triggered release
├── Resources/               # Info.plist, Localizable.xcstrings, README.txt template
├── Tools/                   # icon and DMG background generators
├── docs/                    # INSTALL.md, SCREENSHOTS.md, icon, images/ (README media)
└── Sources/Prism/
    ├── App/                 # main.swift, AppDelegate (menu bar, hotkeys)
    ├── PasteStack/          # paste stack, pasteboard snapshot/restore, HUD
    ├── Transform/           # pure text/JSON/color/URL transforms behind quick actions
    ├── Security/            # sensitive data detector, AES-GCM cipher, Keychain key, vault
    ├── Models/              # ClipItem, Snippet/SnippetFolder (SwiftData), kinds and filters
    ├── Services/            # clipboard, storage, hotkeys (Carbon), pasting, Accessibility,
    │                        # preferences, language, login item, updates
    ├── Utilities/           # hex colors, fuzzy search, relative time, icons
    ├── Views/               # popup menu, preview, Settings, components
    └── Demo/                # screenshot demo mode (only compiled with PRISM_DEMO_BUILD=1)
Tests/PrismTests/            # detector, cipher, transform and paste stack tests (swift test)
```

</details>

## Contributing

Issues and pull requests are welcome. Before opening a pull request:

1. `swift test` passes and the build has no warnings (`./build.sh`).
2. New user-facing strings are in English with a Spanish translation
   (`./scripts/check-localizations.sh`).
3. If the UI changed, regenerate the affected images (`./scripts/make-screenshots.sh <shot>`)
   and check them before committing.

## License

[MIT](LICENSE) © Nonillo
