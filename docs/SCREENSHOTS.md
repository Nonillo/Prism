# Screenshots and GIFs

The images in [`docs/images/`](images/) are real captures of Prism's own windows, taken from
a **demo build** that shows fictional data. Regenerate them with:

```bash
./scripts/make-screenshots.sh                  # every image
./scripts/make-screenshots.sh hero gif-json    # only some of them
SKIP_BUILD=1 ./scripts/make-screenshots.sh     # reuse dist/demo/Prism.app
```

Requirements: macOS 26, `ffmpeg` (`brew install ffmpeg`) and Screen Recording permission for
your terminal. Each launch makes the demo app the active app for a moment (so its windows
render as active), which takes focus from whatever you are doing: don't type while the
script runs.

## Demo mode

`PRISM_DEMO_BUILD=1 ./build.sh` compiles with `-DPRISM_DEMO` into `dist/demo/Prism.app`
(bundle id `dev.local.prism.demo`, ad-hoc signed, separate `.build/demo` scratch path).
Release and normal builds don't contain any of the demo code. In demo mode Prism:

- uses an in-memory store seeded with fictional items (Swift code, JSON, the
  `#6B5CF6` / `#FF6A3D` / `#2DD4BF` colors, apple.com and github.com/Nonillo/Prism links, a
  generated image, `/Applications/Safari.app`, a fake `ghp_` token, pinned items, snippets);
- never reads or writes the real clipboard, history, Keychain or preferences (it uses a
  random in-memory key and a throwaway defaults suite, deleted at the end of the script);
- registers no global shortcuts and has no menu bar item;
- draws a borderless backdrop window with a generated gradient behind the glass, so nothing
  else on your screen can show through.

`PRISM_DEMO_SCENE` picks what is staged and `PRISM_DEMO_APPEARANCE=dark` switches to dark
mode. Animated scenes advance one step on each `SIGUSR1` and log `DEMO_READY`,
`DEMO_STEP n hold=seconds` and `DEMO_END`.

| Scene | Output |
|-------|--------|
| `hero` | `hero.png`: popup and preview bubble |
| `popup` | `popup-light.png`, `popup-dark.png` |
| `actions` | `actions-json.png`: the ⌘K menu on a JSON item |
| `stack` | `paste-stack.png`: stack section, menu bar counter and HUD |
| `sensitive` | `sensitive.png`: a masked token (dark) |
| `settings` | `settings-general-light.png`, `settings-general-dark.png` |
| `recorder` | `shortcut-recorder.png`: the shortcut recorder waiting for keys |
| `gif-stack` | `paste-stack-form.gif`: copying a contact card and pasting it into a form |
| `gif-json` | `quick-actions-json.gif`: ⌘K › Format JSON |
| `gif-search` | `search.gif`: filtering as you type |

## How captures are taken

- Only Prism's own windows are captured, by window ID (`screencapture -l <id>`), never the
  screen or a region. The IDs come from `scripts/window-ids.swift`, which lists the
  on-screen windows of the demo process with `CGWindowListCopyWindowInfo`.
- The backdrop is square and opaque, so no image has transparent edges. The Settings
  window and the backdrop behind it are captured separately (`screencapture -o -l`) and
  composited with ffmpeg, with a drawn soft shadow.
- Stills are opaque @2x PNGs reduced to an 8-bit palette with ffmpeg (`palettegen`/`paletteuse`).
- GIFs have one frame per scripted step, each shown for that step's hold time, rather than a
  fixed frame rate, which keeps them small. They are scaled with Lanczos and quantized with
  an ffmpeg palette.
- Keep `docs/images` under 15 MB in total and each GIF under about 3 MB.

**Always look at every image before committing it.**
