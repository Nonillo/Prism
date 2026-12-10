# Installing Prism

Prism is a menu bar clipboard manager for macOS. It keeps what you copy (text, links,
images, colors, files) so you can paste it again with **⇧⌘V**.

Requires **macOS 26 or later** (Apple silicon Mac).

## 1. Copy the app

1. Download `Prism-<version>.dmg` from the
   [Releases](https://github.com/Nonillo/Prism/releases/latest) page and open it.
2. Drag **Prism** to the **Applications** folder.
3. Eject the "Prism" disk.

(If you were given the `.zip`, unzip it and move `Prism.app` to Applications.)

## 2. Open it the first time

Prism isn't signed by Apple (it's an internal tool with no developer account), so the
first time macOS blocks it with a warning like *"Apple could not verify "Prism" is free of
malware"*. Click **Done** (not "Move to Trash") and pick **one** of these options:

**Option A — System Settings (recommended)**

1. Open **System Settings → Privacy & Security**.
2. Scroll down to the **Security** section: you'll see *""Prism" was blocked…"*.
3. Click **Open Anyway** and confirm with your password or Touch ID.
4. Open Prism again from Applications and click **Open** in the last prompt.

> On current macOS versions the *right-click → Open* trick **no longer** works for this;
> use System Settings or option B.

**Option B — Terminal (one line)**

```bash
xattr -dr com.apple.quarantine /Applications/Prism.app
```

Then open it normally from Applications.

You only need to do this once per version.

## 3. Allow auto-paste (Accessibility)

To paste straight into the app you're using, Prism needs Accessibility access:

1. In Prism: menu bar icon → **Settings… → General → Grant Access**.
2. In **System Settings → Privacy & Security → Accessibility**, turn **Prism** on.

Settings › General updates by itself as soon as access is granted and then just shows
"Auto-paste enabled". Without this permission Prism still works, but it only **copies** the
item and you paste it yourself with ⌘V.

> Installing a new version normally keeps the permission. If auto-paste stops working
> after an update, remove Prism from the Accessibility list (− button) and add it again.

## 4. Basic usage

- **⇧⌘V** opens the Prism menu next to the pointer (configurable in Settings → General).
- Type to search · **↑ ↓** to move · **↩** to paste · **⌘1…⌘9 / ⌘0** quick paste.
- **→ / ←** expand and collapse the "11 – 20", "21 – 30"… groups and snippet folders.
- **⌘P** pins an item (never removed) · **⌘⌫** deletes it · **esc** closes.
- Snippets (saved texts) are created in **Settings → Snippets**.

## 5. Language

Prism follows the macOS language (English or Spanish). To override it, go to
**Settings → General → Language** and pick System, English or Español; Prism restarts to
apply it.

## 6. Open at login (optional)

**Settings → General → "Open Prism at login"**. If macOS asks, approve it in
**System Settings → General → Login Items**.

## Updating

Quit Prism (menu bar icon → Quit Prism), install the new version as in step 1 (replacing
the old one) and repeat step 2. Your history and settings are kept.

The first time a new version opens, macOS asks once whether Prism may use its key in
the Keychain ("Prism wants to use confidential information stored in “dev.local.prism”").
Enter your Mac login password and choose **Always Allow**. That key encrypts your
history on disk; Prism is self-signed, so macOS asks again after each update. If you
choose Deny, your saved history stays intact but Prism can't open it until you allow access.

## Uninstalling

Delete `/Applications/Prism.app`. To remove the data as well:
`~/Library/Application Support/Prism`, plus the "dev.local.prism" item in Keychain Access.
