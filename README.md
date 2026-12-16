# playstream

Simple bash scripts to open video streams in `mpv` using `yt-dlp`, either in a desktop window or directly inside your terminal.

## Scripts

- **`playstream.sh`** — Opens a video stream URL in `mpv` via `yt-dlp` (defaults to up to 1080p non-AV1 for fast startup; override with `PLAYSTREAM_FORMAT` or `--ytdl-format=...`).
- **`playstream-cli.sh`** — Opens a video stream URL inside the terminal using `mpv` (`--vo=tct` by default, with fallback to `caca`; defaults to up to 360p for fast loading and suppresses clashing terminal/stderr logs unless `PLAYSTREAM_DEBUG=1`).
- **`setup.sh`** — Installs required dependencies (`mpv`, `ffmpeg`, `uv`, and `yt-dlp` via `uv tool install`), installs the scripts to `~/.local/share/playstream`, and configures `playstream` and `playstream-cli` aliases in `~/.bashrc`.

## Quick Install (Remote)

Run `setup.sh` directly from GitHub:

```bash
curl -fsSL https://raw.githubusercontent.com/HeapHeapHooray/playstream/main/setup.sh | bash
```

Or with `wget`:

```bash
wget -qO- https://raw.githubusercontent.com/HeapHeapHooray/playstream/main/setup.sh | bash
```

Then reload your shell:

```bash
source ~/.bashrc
```

## Local Install

```bash
git clone https://github.com/HeapHeapHooray/playstream.git
cd playstream
./setup.sh
source ~/.bashrc
```

## Usage

Open a stream in `mpv`:

```bash
playstream "https://www.youtube.com/watch?v=dQw4w9WgXcQ"
```

Open a stream inside the terminal:

```bash
playstream-cli "https://www.youtube.com/watch?v=dQw4w9WgXcQ"
```

Any extra flags are forwarded directly to `mpv`:

```bash
playstream --ytdl-format="bestvideo[height<=720]+bestaudio/best" "<url>"
playstream --no-video "<url>"
PLAYSTREAM_VO=sixel playstream-cli "<url>"
playstream-cli --vo=kitty "<url>"
```
