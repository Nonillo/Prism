#!/usr/bin/env bash
# Verifies that every user-facing string in the code has a Spanish translation.
#
# 1. Compiles the app from scratch with `-emit-localized-strings` to collect every
#    localizable string the Swift compiler sees (SwiftUI literals, String(localized:)…).
# 2. Syncs a temporary copy of Resources/Localizable.xcstrings with them.
# 3. Fails if a string is missing from the catalog, has no `es` translation, or if the
#    catalog contains stale strings that the code no longer uses.
#
# Usage: ./scripts/check-localizations.sh           → check (used in CI)
#        ./scripts/check-localizations.sh --write   → also update Resources/Localizable.xcstrings
#                                                    with new/stale keys (translate them afterwards)
set -euo pipefail

cd "$(dirname "$0")/.."
CATALOG="Resources/Localizable.xcstrings"
LANGS=(es)

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

echo "▸ Extracting localizable strings (clean build)…"
# A separate scratch path forces every file to be recompiled, so no strings are missed.
swift build --scratch-path "$WORK/build" \
    -Xswiftc -emit-localized-strings -Xswiftc -emit-localized-strings-path -Xswiftc "$WORK/strings" \
    >"$WORK/build.log" 2>&1 || { cat "$WORK/build.log"; echo "✗ Build failed"; exit 1; }

shopt -s nullglob
STRINGSDATA=("$WORK"/strings/*.stringsdata)
[[ ${#STRINGSDATA[@]} -gt 0 ]] || { echo "✗ The compiler produced no .stringsdata files"; exit 1; }

mkdir -p "$WORK/catalog"
cp "$CATALOG" "$WORK/catalog/Localizable.xcstrings"
xcrun xcstringstool sync "$WORK/catalog/Localizable.xcstrings" --stringsdata "${STRINGSDATA[@]}"

if [[ "${1:-}" == "--write" ]]; then
    cp "$WORK/catalog/Localizable.xcstrings" "$CATALOG"
    echo "▸ Updated $CATALOG"
fi

echo "▸ Checking translations (${LANGS[*]})…"
/usr/bin/python3 - "$WORK/catalog/Localizable.xcstrings" "$CATALOG" "${LANGS[@]}" <<'PY'
import json, sys

synced_path, committed_path, *langs = sys.argv[1:]
synced = json.load(open(synced_path))["strings"]
committed = json.load(open(committed_path))["strings"]

def translated(entry, lang):
    loc = entry.get("localizations", {}).get(lang)
    if not loc:
        return False
    if "stringUnit" in loc:
        unit = loc["stringUnit"]
        return unit.get("state") == "translated" and unit.get("value", "") != ""
    plural = loc.get("variations", {}).get("plural")
    if plural:
        return "other" in plural and all(v.get("stringUnit", {}).get("state") == "translated" for v in plural.values())
    return False

problems = []
for key, entry in sorted(synced.items()):
    if entry.get("shouldTranslate") is False:
        continue
    if entry.get("extractionState") == "stale":
        problems.append(f"stale (no longer used in code): {key!r}")
        continue
    if key not in committed:
        problems.append(f"missing from {committed_path}: {key!r}")
    for lang in langs:
        if not translated(entry, lang):
            problems.append(f"missing '{lang}' translation: {key!r}")

if problems:
    print("\n".join("✗ " + p for p in problems))
    print(f"\n✗ {len(problems)} localization problem(s). Run ./scripts/check-localizations.sh --write, "
          f"then add the translations to {committed_path}.")
    sys.exit(1)
print(f"✓ {len(synced)} strings, all translated ({', '.join(langs)}).")
PY
