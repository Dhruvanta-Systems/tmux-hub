#!/usr/bin/env bash
# tmux-hub installer for Linux and WSL.
#
#   git clone https://github.com/Dhruvanta-Systems/tmux-hub && cd tmux-hub && ./install.sh
#   curl -fsSL https://raw.githubusercontent.com/Dhruvanta-Systems/tmux-hub/main/install.sh | bash
#
# Installs   ~/.local/bin/tmux-hub   and   ~/.local/share/tmux-hub/ (logo assets).
# On WSL only, also adds a Windows Terminal profile fragment and a Start-menu shortcut.
# Undo everything:  ./install.sh --uninstall      (or: ... | bash -s -- --uninstall)
# Safe to run again: it overwrites its own files and nothing else.
set -euo pipefail

# Everything runs inside main(), so a download cut off midway (curl | bash) executes nothing.
main() {

RAW_BASE="${TMUX_HUB_RAW_BASE:-https://raw.githubusercontent.com/Dhruvanta-Systems/tmux-hub/main}"
BIN_DIR="${HOME}/.local/bin"
BIN="${BIN_DIR}/tmux-hub"
SHARE="${XDG_DATA_HOME:-$HOME/.local/share}/tmux-hub"
LNK_NAME="tmux-hub (split).lnk"

say()  { printf '%s\n' "$*"; }
die()  { printf 'tmux-hub install: %s\n' "$*" >&2; exit 1; }

is_wsl() { [ -n "${WSL_DISTRO_NAME:-}" ] || grep -qi microsoft /proc/version 2>/dev/null; }

# Windows-side paths (WSL only). Sets LAD_WIN, APPDATA_WIN, FRAG_DIR; returns 1 if unavailable.
win_paths() {
  command -v cmd.exe >/dev/null 2>&1 && command -v wslpath >/dev/null 2>&1 || return 1
  LAD_WIN=$(cmd.exe /c 'echo %LOCALAPPDATA%' 2>/dev/null | tr -d '\r') || return 1
  APPDATA_WIN=$(cmd.exe /c 'echo %APPDATA%' 2>/dev/null | tr -d '\r') || APPDATA_WIN=""
  [ -n "$LAD_WIN" ] || return 1
  FRAG_DIR="$(wslpath "$LAD_WIN")/Microsoft/Windows Terminal/Fragments/tmux-hub"
}

uninstall() {
  rm -f "$BIN"
  rm -rf "$SHARE"
  if is_wsl && win_paths; then
    rm -f "$FRAG_DIR/tmux-hub.json" "$FRAG_DIR/tmux-hub.png" "$FRAG_DIR/tmux-hub.ico"
    rmdir "$FRAG_DIR" 2>/dev/null || true
    if [ -n "$APPDATA_WIN" ]; then
      rm -f "$(wslpath "$APPDATA_WIN")/Microsoft/Windows/Start Menu/Programs/$LNK_NAME"
    fi
    say "Windows Terminal fragment and Start-menu shortcut removed (restart Windows Terminal to drop the profiles)."
  fi
  say "tmux-hub removed. Your presets (~/.config/tmux-hub) and log (~/.local/state/tmux-hub.log) were left alone."
  exit 0
}

case "${1:-}" in --uninstall|--remove) uninstall ;; esac

# ── prerequisites ─────────────────────────────────────────────────────────────
missing=()
[ "$(uname -s)" = Linux ] || die "Linux or WSL only (found $(uname -s))."
[ "${BASH_VERSINFO[0]}" -ge 4 ] || missing+=("bash 4 or newer (this is bash ${BASH_VERSION})")
command -v perl >/dev/null 2>&1 || missing+=("perl")
if command -v tmux >/dev/null 2>&1; then
  tv=$(tmux -V 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -n1 || true)
  if [ -z "$tv" ] || [ "${tv%%.*}" -lt 3 ]; then missing+=("tmux 3.0 or newer (found: $(tmux -V 2>/dev/null || echo unknown))"); fi
else
  missing+=("tmux 3.0 or newer (not installed)")
fi
if [ "${#missing[@]}" -gt 0 ]; then
  say "tmux-hub needs the following before it can be installed:"
  printf '  - %s\n' "${missing[@]}"
  say "On Debian/Ubuntu:  sudo apt install tmux perl"
  exit 1
fi

# ── source: this checkout, or download from the same raw URL when piped ───────
SRC=""
if [ -f "${BASH_SOURCE[0]:-}" ]; then
  d="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  [ -f "$d/tmux-hub" ] && [ -d "$d/assets" ] && SRC="$d"
fi
TMP=""
if [ -z "$SRC" ]; then
  if command -v curl >/dev/null 2>&1; then dl() { curl -fsSL --proto '=https' --tlsv1.2 "$1" -o "$2"; }
  elif command -v wget >/dev/null 2>&1; then dl() { wget -q --https-only -O "$2" "$1"; }
  else die "need curl or wget to download the files (or clone the repository and run ./install.sh)."; fi
  TMP=$(mktemp -d)
  trap 'rm -rf "$TMP"' EXIT
  mkdir -p "$TMP/assets"
  for f in tmux-hub assets/tmux-hub.png assets/tmux-hub.ico; do
    dl "$RAW_BASE/$f" "$TMP/$f" || die "could not download $RAW_BASE/$f"
  done
  head -n1 "$TMP/tmux-hub" | grep -q '^#!' || die "downloaded script looks wrong; aborting."
  SRC="$TMP"
fi

# ── install ───────────────────────────────────────────────────────────────────
mkdir -p "$BIN_DIR" "$SHARE"
install -m 0755 "$SRC/tmux-hub" "$BIN"
install -m 0644 "$SRC/assets/tmux-hub.png" "$SRC/assets/tmux-hub.ico" "$SHARE/"
say "installed: $BIN"
case ":$PATH:" in *":$BIN_DIR:"*) ;; *) say "note: $BIN_DIR is not on your PATH; add it to your shell profile." ;; esac

# ── WSL only: Windows Terminal profiles + Start-menu shortcut ─────────────────
if is_wsl; then
  if win_paths; then
    DISTRO="${WSL_DISTRO_NAME:-Ubuntu}"
    mkdir -p "$FRAG_DIR"
    cp "$SHARE/tmux-hub.png" "$SHARE/tmux-hub.ico" "$FRAG_DIR/"
    ICON_WIN=$(printf '%s\\Microsoft\\Windows Terminal\\Fragments\\tmux-hub\\tmux-hub.png' "$LAD_WIN" | sed 's/\\/\\\\/g')   # JSON-escaped
    LOOK='"colorScheme": "tmux hub", "icon": "'"$ICON_WIN"'", "font": { "face": "Cascadia Code", "size": 11 }, "padding": "10", "opacity": 94, "useAcrylic": true, "tabColor": "#2A1E5C", "cursorShape": "bar",'
    cat >"$FRAG_DIR/tmux-hub.json" <<JSON
{
  "schemes": [
    {
      "name": "tmux hub",
      "background": "#0E1026", "foreground": "#E6E8FF", "cursorColor": "#40E0C8", "selectionBackground": "#3A2C7A",
      "black": "#1A1D3A", "red": "#F87171", "green": "#4ADE80", "yellow": "#FFB840",
      "blue": "#60A5FA", "purple": "#A78BFA", "cyan": "#40E0C8", "white": "#C8CCF0",
      "brightBlack": "#5A6090", "brightRed": "#FCA5A5", "brightGreen": "#86EFAC", "brightYellow": "#FFD27A",
      "brightBlue": "#93C5FD", "brightPurple": "#C4B5FD", "brightCyan": "#7EF0DC", "brightWhite": "#FFFFFF"
    }
  ],
  "profiles": [
    {
      "guid": "{3c9f4a52-7d1e-4b8a-9e6f-2a5d6c7b8e91}",
      $LOOK
      "name": "tmux sessions",
      "commandline": "wsl.exe -d $DISTRO -- bash -lc \"exec \$HOME/.local/bin/tmux-hub\"",
      "startingDirectory": null,
      "tabTitle": "tmux sessions",
      "suppressApplicationTitle": true
    },
    {
      "guid": "{3c9f4a52-7d1e-4b8a-9e6f-2a5d6c7b8e92}",
      $LOOK
      "name": "tmux sidebar",
      "commandline": "wsl.exe -d $DISTRO -- bash -lc \"exec \$HOME/.local/bin/tmux-hub --sidebar\"",
      "hidden": true,
      "tabTitle": "tmux sessions",
      "suppressApplicationTitle": true
    },
    {
      "guid": "{3c9f4a52-7d1e-4b8a-9e6f-2a5d6c7b8e93}",
      $LOOK
      "name": "tmux attach",
      "commandline": "wsl.exe -d $DISTRO -- bash -lc \"tmux attach-session || exec bash -l\"",
      "hidden": true
    }
  ]
}
JSON
    say "Windows Terminal profile fragment: $FRAG_DIR/tmux-hub.json (restart Windows Terminal, then pick 'tmux sessions' from the v menu)"
    if [ -n "$APPDATA_WIN" ] && command -v powershell.exe >/dev/null 2>&1; then
      LNK_WIN="$APPDATA_WIN\\Microsoft\\Windows\\Start Menu\\Programs\\$LNK_NAME"
      # One Windows Terminal window: live list on the left, the session on the right.
      LNK_PS="${LNK_WIN//\'/\'\'}"; LAD_PS="${LAD_WIN//\'/\'\'}"   # PowerShell single-quote escaping
      if powershell.exe -NoProfile -Command "\$s=(New-Object -ComObject WScript.Shell).CreateShortcut('$LNK_PS');\$s.TargetPath=\"\$env:LOCALAPPDATA\\Microsoft\\WindowsApps\\wt.exe\";\$s.IconLocation='$LAD_PS\\Microsoft\\Windows Terminal\\Fragments\\tmux-hub\\tmux-hub.ico';\$s.Arguments='-w new new-tab -p \"tmux sidebar\" ; split-pane -V -s 0.8 -p \"tmux attach\"';\$s.Save()" >/dev/null 2>&1; then
        say "Start menu: 'tmux-hub (split)'"
      else
        say "note: could not create the Start-menu shortcut; the Windows Terminal profiles still work."
      fi
    fi
  else
    say "WSL detected, but Windows interop is unavailable (cmd.exe/wslpath): skipped the Windows Terminal setup."
  fi
else
  say "Not WSL: skipped the Windows Terminal setup (not needed). Run: tmux-hub"
fi
}

main "$@"
