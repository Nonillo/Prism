PRISM __VERSION__ — Quick install
=================================

1. Drag Prism to the Applications folder (in this same window).

2. Open it from Applications. The first time, macOS will block it because it isn't
   signed by Apple. Click "Done", then either:
     · System Settings → Privacy & Security → "Open Anyway", or
     · in Terminal:  xattr -dr com.apple.quarantine /Applications/Prism.app
   (Right-click → Open no longer works on current macOS versions.)

3. For auto-paste: Prism → Settings… → General → "Grant Access",
   then turn Prism on in Privacy & Security → Accessibility.

4. Open Prism with ⇧⌘V. ↑↓ to move, ↩ to paste, ⌘K for quick actions, ⌘P to pin,
   Esc to close. Paste stack: ⌃⇧C to start, copy with ⌘C, paste in order with ⌃⌘V.

Requires macOS 26 or later.
Full guide and downloads: https://github.com/Nonillo/Prism
