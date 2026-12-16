#!/usr/bin/env bash
set -euo pipefail

# playstream installer — works both locally (./setup.sh) and remotely:
#   curl -fsSL https://raw.githubusercontent.com/HeapHeapHooray/playstream/main/setup.sh | bash

REPO_OWNER="HeapHeapHooray"
REPO_NAME="playstream"
BRANCH="${PLAYSTREAM_BRANCH:-main}"
RAW_BASE_URL="${PLAYSTREAM_RAW_URL:-https://raw.githubusercontent.com/${REPO_OWNER}/${REPO_NAME}/${BRANCH}}"

INSTALL_DIR="${PLAYSTREAM_INSTALL_DIR:-$HOME/.local/share/playstream}"
BIN_DIR="${PLAYSTREAM_BIN_DIR:-$HOME/.local/bin}"
BASHRC="${PLAYSTREAM_BASHRC:-$HOME/.bashrc}"

UV_INSTALLER_URL="https://astral.sh/uv/install.sh"
SCRIPTS=("playstream.sh" "playstream-cli.sh")

log() {
    printf '[playstream] %s\n' "$*"
}

err() {
    printf '[playstream] Error: %s\n' "$*" >&2
}

download_file() {
    local url="$1"
    local dest="$2"

    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "$url" -o "$dest"
    elif command -v wget >/dev/null 2>&1; then
        wget -qO "$dest" "$url"
    else
        err "Neither curl nor wget is available to download $url"
        return 1
    fi
}

run_privileged() {
    if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
        "$@"
    elif command -v sudo >/dev/null 2>&1; then
        sudo "$@"
    else
        err "Root privileges are required to install system packages, and sudo was not found."
        return 1
    fi
}

install_system_deps() {
    local missing=()

    command -v mpv >/dev/null 2>&1 || missing+=("mpv")
    command -v ffmpeg >/dev/null 2>&1 || missing+=("ffmpeg")

    if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
        missing+=("curl")
    fi

    if [[ ${#missing[@]} -eq 0 ]]; then
        log "System dependencies (mpv, ffmpeg) are already installed."
        return 0
    fi

    log "Installing missing system dependencies: ${missing[*]}"

    if command -v apt-get >/dev/null 2>&1; then
        run_privileged env DEBIAN_FRONTEND=noninteractive apt-get update -qq </dev/null
        run_privileged env DEBIAN_FRONTEND=noninteractive apt-get install -y "${missing[@]}" </dev/null
    elif command -v pacman >/dev/null 2>&1; then
        run_privileged pacman -Sy --noconfirm --needed "${missing[@]}" </dev/null
    elif command -v dnf >/dev/null 2>&1; then
        run_privileged dnf install -y "${missing[@]}" </dev/null
    elif command -v zypper >/dev/null 2>&1; then
        run_privileged zypper --non-interactive install "${missing[@]}" </dev/null
    elif command -v apk >/dev/null 2>&1; then
        run_privileged apk add --no-cache "${missing[@]}" </dev/null
    elif command -v brew >/dev/null 2>&1; then
        brew install "${missing[@]}" </dev/null
    else
        err "Unsupported package manager. Please install manually: ${missing[*]}"
        return 1
    fi
}

install_uv() {
    export PATH="$BIN_DIR:$HOME/.local/bin:$HOME/.cargo/bin:$PATH"

    if command -v uv >/dev/null 2>&1; then
        log "uv is already installed at $(command -v uv)"
        return 0
    fi

    log "Installing uv into $BIN_DIR..."
    mkdir -p "$BIN_DIR"

    local tmp_installer
    tmp_installer="$(mktemp)"
    if ! download_file "$UV_INSTALLER_URL" "$tmp_installer"; then
        rm -f "$tmp_installer"
        err "Failed to download uv installer from $UV_INSTALLER_URL"
        return 1
    fi

    if ! env UV_INSTALL_DIR="$BIN_DIR" UV_NO_MODIFY_PATH=1 sh "$tmp_installer" </dev/null; then
        rm -f "$tmp_installer"
        err "uv installation failed."
        return 1
    fi
    rm -f "$tmp_installer"

    if ! command -v uv >/dev/null 2>&1; then
        err "uv was installed but could not be found in PATH ($BIN_DIR)."
        return 1
    fi

    log "Installed $(uv --version)"
}

install_yt_dlp() {
    export PATH="$BIN_DIR:$HOME/.local/bin:$PATH"
    mkdir -p "$BIN_DIR"

    if uv tool list 2>/dev/null | grep -q '^yt-dlp '; then
        log "yt-dlp is already installed via uv; ensuring latest version..."
        UV_TOOL_BIN_DIR="$BIN_DIR" uv tool upgrade yt-dlp </dev/null \
            || log "Warning: could not upgrade yt-dlp; keeping existing installation."
    else
        log "Installing yt-dlp via uv..."
        UV_TOOL_BIN_DIR="$BIN_DIR" uv tool install --force yt-dlp </dev/null
    fi

    if command -v yt-dlp >/dev/null 2>&1; then
        log "yt-dlp ready ($(yt-dlp --version 2>/dev/null || echo 'unknown version')) at $(command -v yt-dlp)"
    else
        err "yt-dlp installation completed, but yt-dlp was not found in $BIN_DIR."
        return 1
    fi
}

install_scripts() {
    mkdir -p "$INSTALL_DIR"

    local script_dir=""
    if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
        script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    fi

    local script
    for script in "${SCRIPTS[@]}"; do
        local dest="$INSTALL_DIR/$script"
        if [[ -n "$script_dir" && -f "$script_dir/$script" ]]; then
            log "Installing local $script -> $dest"
            if [[ "$script_dir/$script" != "$dest" ]]; then
                cp "$script_dir/$script" "$dest"
            fi
        else
            log "Downloading $script from ${RAW_BASE_URL}/${script}..."
            local tmp_file
            tmp_file="$(mktemp "${INSTALL_DIR}/${script}.XXXXXX")"
            if ! download_file "${RAW_BASE_URL}/${script}" "$tmp_file"; then
                rm -f "$tmp_file"
                err "Failed to download $script"
                return 1
            fi
            mv "$tmp_file" "$dest"
        fi
        chmod +x "$dest"
    done
}

configure_bashrc() {
    local start_marker="# >>> playstream >>>"
    local end_marker="# <<< playstream <<<"

    mkdir -p "$(dirname "$BASHRC")"
    touch "$BASHRC"

    local tmp_file
    tmp_file="$(mktemp "${BASHRC}.XXXXXX")"

    awk -v start="$start_marker" -v end="$end_marker" '
        $0 == start { skip = 1; next }
        $0 == end   { skip = 0; next }
        !skip       { print }
    ' "$BASHRC" > "$tmp_file"

    cat >> "$tmp_file" <<EOF
${start_marker}
case ":\$PATH:" in
    *":${BIN_DIR}:"*) ;;
    *) export PATH="${BIN_DIR}:\$PATH" ;;
esac
alias playstream="${INSTALL_DIR}/playstream.sh"
alias playstream-cli="${INSTALL_DIR}/playstream-cli.sh"
${end_marker}
EOF

    mv "$tmp_file" "$BASHRC"
    log "Updated $BASHRC with playstream and playstream-cli aliases."
}

main() {
    log "Starting playstream setup..."
    install_system_deps
    install_uv
    install_yt_dlp
    install_scripts
    configure_bashrc

    echo ""
    log "Setup complete!"
    log "Scripts installed to: $INSTALL_DIR"
    log "Reload your shell to start using playstream:"
    echo "  source \"$BASHRC\""
    echo ""
    echo "Usage:"
    echo "  playstream <url>"
    echo "  playstream-cli <url>"
}

main "$@"
