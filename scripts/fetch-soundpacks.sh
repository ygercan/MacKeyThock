#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_BASE="$ROOT_DIR/Resources/SoundPacks"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

FFMPEG="${FFMPEG_BIN:-/opt/homebrew/bin/ffmpeg}"
if ! command -v "$FFMPEG" >/dev/null 2>&1; then
    FFMPEG="$(command -v ffmpeg || true)"
fi
if [ -z "$FFMPEG" ]; then
    echo "Error: ffmpeg not found." >&2
    exit 1
fi

PACKS=(
    "eg-oreo|oreo.ogg"
    "topre-purple-hybrid-pbt|sound.ogg"
    "eg-crystal-purple|purple.ogg"
    "cherrymx-black-pbt|sound.ogg"
    "cherrymx-blue-pbt|sound.ogg"
)

BASE_URL="https://raw.githubusercontent.com/hainguyents13/mechvibes/main/soundpacks/keyboard"

mkdir -p "$OUT_BASE"

for entry in "${PACKS[@]}"; do
    IFS="|" read -r pack_id ogg_name <<< "$entry"
    echo "Fetching $pack_id ($ogg_name)..."

    pack_tmp="$TMP_DIR/$pack_id"
    pack_out="$OUT_BASE/$pack_id"
    mkdir -p "$pack_tmp" "$pack_out"

    curl -fsSL "$BASE_URL/$pack_id/config.json" -o "$pack_tmp/config.json"
    curl -fsSL "$BASE_URL/$pack_id/$ogg_name" -o "$pack_tmp/$ogg_name"

    "$FFMPEG" -hide_banner -loglevel error -y \
        -i "$pack_tmp/$ogg_name" \
        -ac 1 -ar 48000 -c:a flac \
        "$pack_out/sound.flac"

    python3 - "$pack_tmp/config.json" "$pack_out/config.json" << 'PY'
import json, sys

src_path, dst_path = sys.argv[1], sys.argv[2]
with open(src_path, "r", encoding="utf-8") as f:
    data = json.load(f)

data["audio_file"] = "sound.flac"
with open(dst_path, "w", encoding="utf-8") as f:
    json.dump(data, f, ensure_ascii=False, indent=2)
PY

    echo "  -> $pack_out/sound.flac ($(du -h "$pack_out/sound.flac" | awk '{print $1}'))"
done

echo "All 5 Mechvibes sound packs downloaded and converted."
