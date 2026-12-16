#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'EOF'
Usage: playstream [mpv-options...] <url>

Open a video stream in mpv using yt-dlp.

Environment variables:
  PLAYSTREAM_FORMAT  yt-dlp format selector (default: up to 1080p, non-AV1 preferred).

Examples:
  playstream "https://www.youtube.com/watch?v=dQw4w9WgXcQ"
  playstream --ytdl-format="bestvideo[height<=720]+bestaudio/best" "<url>"
  playstream --no-video "<url>"
EOF
}

if [[ $# -eq 0 || "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    usage
    if [[ $# -eq 0 ]]; then
        exit 1
    fi
    exit 0
fi

export PATH="$HOME/.local/bin:$PATH"

if ! command -v mpv >/dev/null 2>&1; then
    echo "Error: mpv is not installed. Run setup.sh to install dependencies." >&2
    exit 1
fi

YTDLP_BIN="$(command -v yt-dlp || true)"
if [[ -z "$YTDLP_BIN" ]]; then
    echo "Error: yt-dlp is not installed. Run setup.sh to install dependencies." >&2
    exit 1
fi

DEFAULT_FORMAT="${PLAYSTREAM_FORMAT:-bestvideo[height<=1080][vcodec!^=av01]+bestaudio/bestvideo[height<=1080]+bestaudio/best[height<=1080]/best}"

exec mpv \
    --ytdl=yes \
    --ytdl-format="$DEFAULT_FORMAT" \
    --ytdl-raw-options-append="no-playlist=" \
    --script-opts-append="ytdl_hook-ytdl_path=$YTDLP_BIN" \
    --script-opts-append="ytdl_hook-try_ytdl_first=yes" \
    "$@"
