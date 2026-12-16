#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'EOF'
Usage: playstream-cli [mpv-options...] <url>

Open a video stream inside the terminal in mpv using yt-dlp.

Environment variables:
  PLAYSTREAM_VO   Terminal video output driver (default: tct, fallback: caca).
                  Common values: tct, sixel, kitty, caca

Examples:
  playstream-cli "https://www.youtube.com/watch?v=dQw4w9WgXcQ"
  PLAYSTREAM_VO=sixel playstream-cli "<url>"
  playstream-cli --vo=kitty "<url>"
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

VO="${PLAYSTREAM_VO:-tct}"
VO_LIST="$(mpv --vo=help 2>/dev/null || true)"
if ! grep -qw "$VO" <<<"$VO_LIST"; then
    if [[ -n "${PLAYSTREAM_VO:-}" ]]; then
        echo "Warning: requested video output '$VO' is not supported by this mpv build." >&2
    fi
    if grep -qw "tct" <<<"$VO_LIST"; then
        VO="tct"
    elif grep -qw "caca" <<<"$VO_LIST"; then
        VO="caca"
    else
        echo "Error: no supported terminal video output (tct/caca) found in mpv." >&2
        exit 1
    fi
fi

exec mpv \
    --vo="$VO" \
    --ytdl=yes \
    --script-opts-append="ytdl_hook-ytdl_path=$YTDLP_BIN" \
    "$@"
