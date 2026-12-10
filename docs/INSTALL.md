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

1. Open **System Settings › Privacy & Security**.
2. Scroll down to the **Security** section: you'll see *""Prism" was blocked…"*.
3. Click **Open Anyway** and confirm with your password or Touch ID.
4. Open Prism again from Applications and click **Open** in the last prompt.

> On current macOS versions the *right-click › Open* trick **no longer** works for this;
> use System Settings or option B.

**Option B — Terminal (one line)**

```bash
xattr -dr com.apple.quarantine /Applications/Prism.app
```

Then open it normally from Applications.

You only need to do this once per version.

## 3. Allow auto-paste (Accessibility)

To paste straight into the app you're using, Prism needs Accessibility access:

1. In Prism: menu bar icon › **Settings… › General › Grant Access**.
2. In **System Settings › Privacy & Security › Accessibility**, turn **Prism** on.

Settings › General updates by itself as soon as access is granted and then just shows
"Auto-paste enabled". Without this permission Prism still works, but it only **copies** the
item and you paste it yourself with ⌘V.

> Installing a new version normally keeps the permission. If auto-paste stops working
> after an update, remove Prism from the Accessibility list (− button) and add it again.

## 4. Using Prism

### The popup

Press **⇧⌘V** anywhere. The Prism popup opens next to your pointer with everything you've
copied: text, links, images, colors and files, each with the icon of the app it came from.

- **Type** to search (it ignores accents and upper/lower case). The icons under the search
  field filter by type: all, text, images, links, colors, files, pinned.
- **↑ ↓** move · **↩** pastes · **⌥↩** pastes as plain text (no fonts or colors).
- **⌘1 … ⌘9, ⌘0** paste one of the 10 most recent items straight away.
- Older items are grouped as "11 – 20", "21 – 30"…: **→** opens a group, **←** closes it.
- **⌘P** pins an item (pinned items are never removed) · **⌘⌫** deletes it.
- **Esc** clears the search, or closes the popup.

You can also right-click any item for the same options.

### Quick actions (⌘K)

Quick actions transform an item before pasting it: format messy JSON, change text to
UPPERCASE or camelCase, convert a color to `rgb()`, clean tracking junk out of a link…

<img src="images/actions-json.png" width="300" alt="The quick actions list for a JSON item">

1. Open the popup with **⇧⌘V**.
2. Select an item with **↑ ↓** (or by hovering over it).
3. Press **⌘K**. You'll see only the actions that make sense for that item:
   - **Text:** UPPERCASE, lowercase, Title Case, camelCase, snake_case, kebab-case,
     trim spaces, join into one line, sort lines, remove duplicate lines, count words.
   - **JSON:** format (pretty-print) or minify.
   - **Colors:** HEX, `rgb()`, `hsl()`, SwiftUI and `0xRRGGBB`.
   - **Links:** open, remove tracking parameters, copy the domain.
   - **Encoding:** Base64 and URL encode/decode.
   - **Files:** reveal in Finder, copy the path, copy the file name.
4. Type to filter the list, then **↩** pastes the result or **⌥↩** only copies it.
   **Esc** closes the list. The original item in your history is left as it was.

You can also right-click an item › **Actions**.

> **⌘K only works inside the Prism popup, with an item selected.** Pressing ⌘K in another
> app does whatever that app does with ⌘K; open Prism first with ⇧⌘V.

### Paste stack: copy several things, paste them in order

Perfect for filling in forms. Example: copying a contact into a "New contact" form.

<img src="images/paste-stack-form.gif" width="560" alt="Copying four contact fields and pasting them into a form, one per field">

1. Press **⌃⇧C** to start the stack (or menu bar icon › **Start Paste Stack**).
   A small message confirms it, and the menu bar icon shows a counter.
2. Copy the name, the email and the phone as usual with **⌘C**. Each copy joins the
   stack (the counter goes up: 1, 2, 3).
3. Click the first field of the form and press **⌃⌘V**: the name is pasted.
4. Move to the next field and press **⌃⌘V** again: the email. Then the phone.
5. When the last item is pasted, the stack turns itself off.

Good to know:

- **⌘C and ⌘V never change.** The stack only uses ⌃⇧C and ⌃⌘V. After each stack paste,
  your normal clipboard is put back, so ⌘V still pastes what it did before.
- **First copied, first pasted.** To paste the last copied first, turn on
  **Settings › General › Paste Stack › Reverse order**.
- **Stopping:** press ⌃⇧C again, press **Esc** while the stack is on, use the **Stop**
  button at the top of the popup, or the menu bar item. It also stops by itself after 10
  minutes without use (change this in **Stop after inactivity**).
- The stack lives in memory only and is never saved to disk. Passwords and other
  sensitive items in it are shown masked.
- **Without Accessibility access** (step 3), ⌃⌘V can't paste for you: it puts the next item
  on the clipboard and you press ⌘V yourself.
- Both shortcuts can be changed in **Settings › General › Paste Stack**.

### Snippets, pinned items and the menu bar

- **Snippets** are texts you use often (an address, a signature…). Create them, in folders
  if you like, in **Settings › Snippets**. They appear in the popup and in search.
- **Pinned items** (⌘P) stay at the top and are never deleted automatically.
- **Menu bar icon:** shows your 10 most recent items. Click one (or press **1 … 0**) to
  paste it; hold **⌥** to paste it as plain text.

### Sensitive data

Prism recognizes tokens, API keys, private keys, passwords and card numbers. They're
masked everywhere (`ghp_••••••a3f`) and deleted automatically after 5 minutes unless you
pin them. Change the time (or turn detection off) in **Settings › General › Privacy**.

### Privacy

- Your history is stored **only on your Mac**, **encrypted**, with a key kept in your
  Keychain. Nothing is sent anywhere; Prism only goes online when you click
  **Check for Updates**, to ask GitHub for the latest version number.
- After each update macOS asks once for access to that key: see [Updating](#updating).
- Password managers (1Password, Bitwarden, Keychain Access…) are ignored. Add any other app
  in **Settings › Exclusions** and Prism won't record what you copy there.
- **Settings › General › Pause capture** stops recording until you turn it back on.

### Settings at a glance

| Where | What you can change |
|-------|---------------------|
| **General › History** | How many items to keep (50 to 1000), capture images, pause, clear history |
| **General › Popup** | The ⇧⌘V shortcut (click it and press a new combination), auto-paste, always plain text, preview |
| **General › Paste Stack** | Its two shortcuts, reverse order, stop after inactivity |
| **General › Privacy** | Sensitive data detection and how long those items are kept |
| **General › System** | Language (System, English, Español) and **Open Prism at login** |
| **Appearance** | Accent color |
| **Exclusions** | Apps whose copies are never recorded |
| **Snippets** | Your saved texts and folders |
| **About** | Version and **Check for Updates** |

To change a shortcut, click it, press the new combination, and you're done. **Esc**
cancels; **⌫** goes back to the default.

### Shortcuts cheat sheet

| Shortcut | What it does |
|----------|--------------|
| **⇧⌘V** | Open or close the popup |
| **⌃⇧C** | Start or stop the paste stack |
| **⌃⌘V** | Paste the next stack item (only while the stack is on) |
| **↑ ↓** | Move through the list |
| **→ / ←** | Open or close a group ("11 – 20") or snippet folder |
| **↩** | Paste |
| **⌥↩** | Paste as plain text |
| **⌘1 … ⌘9, ⌘0** | Paste the item with that number |
| **⌘K** | Quick actions for the selected item |
| **⌘P** | Pin or unpin |
| **⌘⌫** | Delete |
| **⇥** | Jump to the next section (Pinned, History, Snippets) |
| **⌘← ⌘→** | Switch filter |
| **⌘,** | Settings |
| **Esc** | Clear the search, or close |

## 5. Language

Prism follows the macOS language (English or Spanish). To override it, go to
**Settings › General › Language** and pick System, English or Español; Prism restarts to
apply it.

## 6. Open at login (optional)

**Settings › General › Open Prism at login**. If macOS asks, approve it in
**System Settings › General › Login Items**.

## Updating

**Settings › About › Check for Updates** tells you when there's a new version and opens
the download. Prism never installs anything by itself.

Quit Prism (menu bar icon › Quit Prism), install the new version as in step 1 (replacing
the old one) and repeat step 2. Your history, snippets and settings are kept.

The first time a new version opens, macOS asks once whether Prism may use its key in
the Keychain ("Prism wants to use confidential information stored in “dev.local.prism”").
Enter your Mac login password and choose **Always Allow**. That key encrypts your
history on disk; Prism is self-signed, so macOS asks again after each update. If you
choose Deny, your saved history stays intact but Prism can't open it until you allow access.

## Uninstalling

Delete `/Applications/Prism.app`. To remove the data as well:
`~/Library/Application Support/Prism`, plus the "dev.local.prism" item in Keychain Access.
