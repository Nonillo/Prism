#!/bin/bash
# Regenerates the README screenshots and GIFs in docs/images/ from the demo build.
#
#   ./scripts/make-screenshots.sh            # everything
#   ./scripts/make-screenshots.sh hero gif-json   # only some shots
#
# Privacy: every capture targets one of Prism's own windows by CGWindowID
# (`screencapture -l`), never the screen or a region. The demo build shows fictional
# data, never reads the real clipboard, history, Keychain or preferences, and draws its
# own backdrop window behind the glass so nothing else on screen can show through.
# Still, look at every image before committing it.
#
# Requires: ffmpeg (brew install ffmpeg) and Screen Recording permission for the terminal.
# Set SKIP_BUILD=1 to reuse an existing dist/demo/Prism.app.
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=docs/images
WORK="$PWD/.build/screenshots-work"
rm -rf "$WORK" && mkdir -p "$WORK"
APP="$PWD/dist/demo/Prism.app"
APP_BIN="$APP/Contents/MacOS/Prism"
IDS=.build/tools/window-ids
PID=""

cleanup() {
    [ -n "$PID" ] && kill "$PID" 2>/dev/null || true
    rm -rf "$WORK"
    # The demo's throwaway preferences (its own suite and its bundle domain).
    defaults delete dev.local.prism.demo.prefs >/dev/null 2>&1 || true
    defaults delete dev.local.prism.demo >/dev/null 2>&1 || true
}
trap cleanup EXIT

command -v ffmpeg >/dev/null || { echo "ffmpeg is required (brew install ffmpeg)" >&2; exit 1; }
[ "${SKIP_BUILD:-0}" = 1 ] || PRISM_DEMO_BUILD=1 ./build.sh
mkdir -p .build/tools "$OUT"
if [ ! -x "$IDS" ] || [ scripts/window-ids.swift -nt "$IDS" ]; then
    swiftc -O scripts/window-ids.swift -o "$IDS"
fi

# wait_for <pattern> <file> [seconds]
wait_for() {
    local tries=$(( ${3:-20} * 10 ))
    until /usr/bin/grep -q "$1" "$2" 2>/dev/null; do
        tries=$((tries - 1))
        [ "$tries" -gt 0 ] || { echo "timed out waiting for '$1'" >&2; cat "$2" >&2; return 1; }
        sleep 0.1
    done
}

# launch <scene> <light|dark>
launch() {
    LOG="$WORK/$1-$2.log"
    : >"$LOG"
    # Launched through LaunchServices so the demo becomes the active app (key windows
    # render as active, not dimmed).
    open -n --env PRISM_DEMO_SCENE="$1" --env PRISM_DEMO_APPEARANCE="$2" --stderr "$LOG" \
        "$APP" --args -AppleLanguages "(en)" -AppleLocale en_US
    PID=""
    for _ in $(seq 50); do
        PID=$(pgrep -n -f "$APP_BIN" || true)
        [ -n "$PID" ] && break
        sleep 0.1
    done
    [ -n "$PID" ] || { echo "demo app did not start" >&2; return 1; }
    wait_for DEMO_READY "$LOG"
    sleep 0.4
}

quit() {
    kill "$PID" 2>/dev/null || true
    while kill -0 "$PID" 2>/dev/null; do sleep 0.1; done
    PID=""
}

# window_id <stage|settings>: one of the demo process's own windows, by title.
window_id() {
    local id
    if [ "$1" = stage ]; then
        id=$("$IDS" "$PID" | awk -F'\t' '$3 == "PrismDemoStage" { print $1; exit }')
    else
        id=$("$IDS" "$PID" | awk -F'\t' '$3 != "PrismDemoStage" && $3 != "" { print $1; exit }')
    fi
    [ -n "$id" ] || { echo "no $1 window for pid $PID" >&2; "$IDS" "$PID" >&2; return 1; }
    echo "$id"
}

# window_origin <id>: "x y" of a window in points (top-left origin).
window_origin() {
    "$IDS" "$PID" | awk -F'\t' -v id="$1" '$1 == id { split($4, p, ","); print p[1], p[2]; exit }'
}

# Shrinks a capture to an opaque 8-bit palette PNG, keeping the @2x size.
optimize_png() {
    ffmpeg -loglevel error -y -i "$1" -vf \
        "format=rgb24,split[a][b];[a]palettegen=max_colors=256:reserve_transparent=0:stats_mode=full[p];[b][p]paletteuse=dither=sierra2_4a" \
        -pix_fmt pal8 "$2"
}

# still <scene> <appearance> <output-name> [stage|settings]
still() {
    local target=${4:-stage}
    launch "$1" "$2"
    local stage; stage=$(window_id stage)
    screencapture -x -o -l "$stage" "$WORK/raw.png"
    if [ "$target" = settings ]; then
        # The Settings window sits on the backdrop window. Each is captured on its own, so
        # composite them here (with a drawn shadow) into one opaque image.
        local win; win=$(window_id settings)
        screencapture -x -o -l "$win" "$WORK/window.png"
        local sx sy wx wy
        read -r sx sy <<<"$(window_origin "$stage")"
        read -r wx wy <<<"$(window_origin "$win")"
        local scale; scale=$(( $(sips -g pixelWidth "$WORK/raw.png" | awk '/pixelWidth/ { print $2 }') \
                               / $("$IDS" "$PID" | awk -F'\t' -v id="$stage" '$1 == id { split($2, s, "x"); print s[1] }') ))
        local x=$(( (wx - sx) * scale )) y=$(( (wy - sy) * scale )) pad=$(( 60 * scale ))
        quit
        ffmpeg -loglevel error -y -i "$WORK/raw.png" -i "$WORK/window.png" -filter_complex \
            "[1]split[win][s];[s]format=rgba,pad=iw+2*$pad:ih+2*$pad:$pad:$pad:color=black@0,colorchannelmixer=rr=0:gg=0:bb=0:aa=0.45,boxblur=luma_radius=$((22 * scale)):luma_power=2:alpha_radius=$((22 * scale)):alpha_power=2[sh];[0][sh]overlay=$((x - pad)):$((y - pad + 14 * scale))[bg];[bg][win]overlay=$x:$y,format=rgb24" \
            -frames:v 1 "$WORK/composite.png"
        mv "$WORK/composite.png" "$WORK/raw.png"
    else
        quit
    fi
    optimize_png "$WORK/raw.png" "$OUT/$3.png"
    echo "  $OUT/$3.png ($(du -h "$OUT/$3.png" | cut -f1 | tr -d ' '))"
}

# gif <scene> <output-name> <width>: one frame per scripted step, timed by the step holds.
gif() {
    launch "$1" light
    local id; id=$(window_id stage)
    local frames="$WORK/$1"; mkdir -p "$frames"
    local count; count=$(sed -n 's/.*DEMO_READY steps=\([0-9]*\).*/\1/p' "$LOG")
    local list="$frames/list.txt"; : >"$list"
    local i=0 hold
    while :; do
        hold=$(if [ "$i" = 0 ]; then sed -n 's/.*DEMO_READY.*hold=\([0-9.]*\).*/\1/p' "$LOG"
               else sed -n "s/.*DEMO_STEP $i hold=\([0-9.]*\).*/\1/p" "$LOG"; fi)
        screencapture -x -o -l "$id" "$frames/$(printf %03d "$i").png"
        printf "file '%s'\nduration %s\n" "$frames/$(printf %03d "$i").png" "$hold" >>"$list"
        i=$((i + 1))
        [ "$i" -lt "$count" ] || break
        kill -USR1 "$PID"
        wait_for "DEMO_STEP $i " "$LOG"
        sleep 0.35   # let the step's animation settle
    done
    printf "file '%s'\n" "$frames/$(printf %03d $((i - 1))).png" >>"$list"   # concat needs the last frame twice
    quit
    # One GIF frame per step with its own delay (no fixed frame rate): far smaller files.
    ffmpeg -loglevel error -y -f concat -safe 0 -i "$list" -vf \
        "format=rgb24,scale=$3:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=192:reserve_transparent=0:stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" \
        -fps_mode vfr -loop 0 "$OUT/$2.gif"
    echo "  $OUT/$2.gif ($(du -h "$OUT/$2.gif" | cut -f1 | tr -d ' '))"
}

ALL=(hero popup-light popup-dark actions-json paste-stack sensitive
     settings-general-light settings-general-dark shortcut-recorder
     gif-stack gif-json gif-search)
SHOTS=("$@")
[ ${#SHOTS[@]} -gt 0 ] || SHOTS=("${ALL[@]}")

echo "Capturing into $OUT/"
for shot in "${SHOTS[@]}"; do
    case "$shot" in
        hero)                   still hero light hero ;;
        popup-light)            still popup light popup-light ;;
        popup-dark)             still popup dark popup-dark ;;
        actions-json)           still actions light actions-json ;;
        paste-stack)            still stack light paste-stack ;;
        sensitive)              still sensitive dark sensitive ;;
        settings-general-light) still settings light settings-general-light settings ;;
        settings-general-dark)  still settings dark settings-general-dark settings ;;
        shortcut-recorder)      still recorder light shortcut-recorder settings ;;
        settings-appearance)    still appearance light settings-appearance settings ;;   # not in the README
        gif-stack)              gif gif-stack paste-stack-form 860 ;;
        gif-json)               gif gif-json quick-actions-json 860 ;;
        gif-search)             gif gif-search search 720 ;;
        *) echo "unknown shot: $shot" >&2; exit 2 ;;
    esac
done
echo "Total: $(du -ch "$OUT"/*.png "$OUT"/*.gif 2>/dev/null | tail -1 | cut -f1)"
