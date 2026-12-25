# tmux-hub

A small, colourful menu for all your tmux sessions. See every session at a glance,
open one with a click or a number, start new ones, send a quick line without opening,
peek at the output, and close sessions safely. One bash script, no daemon, no network.

```
   ▄▄▄▄  ╭───────╮
   ▀▀▀▀  │ ❯ _   │   t m u x   h u b
   ▀▀▀▀  ╰───────╯   4 sessions · Wed 14:02:11

  #   session                    running  quiet     open                 last line
  1   api-server                 node     12s       yes                  listening on :8080
  2   docs                       bash     3m                             Build finished in 4.2s
  3   build                      make     41s                 ● waiting  Overwrite dist/? (y/n)
  4   notes                      vim      2h                             -- INSERT --

  ● 1 may be waiting for you
   ↑↓ move   Enter/click/1-99 open   n new   s send a line   p peek   k close   q quit
  inside a session: Ctrl-b d back here · Ctrl-b s switch with previews
```

Rows are one line each, sized to your window, and clickable. A session whose recent
output looks like a prompt waiting for you (`(y/n)`, `Press Enter`, `password:` ...) is
flagged with `● waiting`. This is a heuristic, not a guarantee.

## Requirements

- Linux or WSL (macOS is not supported)
- bash 4 or newer, tmux 3.0 or newer, perl
- a terminal with 24-bit colour and mouse support (Windows Terminal, kitty, iTerm2, most modern ones)

## Install

Either clone and run the installer:

```sh
git clone https://github.com/Dhruvanta-Systems/tmux-hub
cd tmux-hub && ./install.sh
```

or use the one-liner, which downloads the files from this repository's raw URL:

```sh
curl -fsSL https://raw.githubusercontent.com/Dhruvanta-Systems/tmux-hub/main/install.sh | bash
```

It installs `~/.local/bin/tmux-hub` and the logo assets in `~/.local/share/tmux-hub`.
Make sure `~/.local/bin` is on your `PATH`. The installer checks the requirements and
tells you what is missing. Running it again is safe.

On **WSL** it also adds a Windows Terminal profile fragment (it never edits your
`settings.json`) and a Start-menu shortcut "tmux-hub (split)". Restart Windows Terminal
to see the "tmux sessions" profile. On plain Linux this step is skipped.

## Use

```sh
tmux-hub              # the full menu
tmux-hub --sidebar    # narrow live list for the left pane of a split
```

| Key | Action |
| --- | --- |
| `↑` `↓` or the mouse wheel | move the cursor |
| `Enter`, a click, or `1`-`99` | open that session |
| `n` | new session (name, folder, then a preset or any command) |
| `s` | send one line of text to a session without opening it, then show its output |
| `p` | peek at the last lines of a session |
| `k` | close (kill) a session; you must type its name again to confirm |
| `q` | quit |

Inside a session: `Ctrl-b d` returns to the menu, `Ctrl-b s` switches with previews,
`Ctrl-b [` scrolls back through earlier output (`q` ends; the mouse wheel does the same).
While scrolling, typing goes to tmux rather than the program, so the status bar turns
amber and reads **SCROLLING — press q to go back** until you leave.
The status bar shows **menu** and **switch** as clickable labels. The hub adds this look
through two tmux hooks (slot 7 of `client-attached` and `client-session-changed`), so
every session you reach, including through tmux's own picker, looks the same. It also
turns tmux mouse mode on for those sessions and adds one server-wide root binding for
status-bar clicks that acts only on those labels; any other status click keeps tmux's
default. That binding replaces any custom `MouseDown1Status` binding you set yourself.
With mouse mode on, hold Shift while dragging to select text for your terminal's clipboard.
The hooks also apply on a plain `tmux attach`, until the tmux server restarts, and they
overwrite anything you had in slot 7 of those two hooks. To undo them now:
`tmux set-hook -gu 'client-attached[7]' \; set-hook -gu 'client-session-changed[7]'`.

### Sidebar and split

`tmux-hub --sidebar` is a compact list meant for a narrow left pane. A click or number
switches whatever tmux client you used most recently (the pane on the right). On WSL the
Start-menu shortcut opens exactly this layout in one Windows Terminal window: the sidebar
on the left, the session on the right. Elsewhere, run `tmux-hub --sidebar` in one pane
and `tmux attach` in the other.

## Presets

The `n` key offers a list of programs to start in a new session. Defaults:
`shell`, `claude`, `codex`, `agy`, plus "other command". To change them, create
`~/.config/tmux-hub/presets` (or `$XDG_CONFIG_HOME/tmux-hub/presets`) with one
`label|command` per line. `{name}` is replaced by the session name. An empty command
means a plain shell. Blank lines and lines starting with `#` are ignored.

```
# label|command
shell|
python|python3 -q
logs|journalctl -f
editor|nvim
agent|my-agent --session {name}
```

When a program exits, the session drops to a shell so its last output is not lost.
If the file has no valid lines, the defaults are used.

## Security notes

- **No network listener.** It runs in your terminal and talks only to your local tmux.
- **Refuses scripted input.** It exits unless both stdin and stdout are terminals, so a
  script or pipe cannot use the menu to type into another session.
- **The log records lengths only.** `~/.local/state/tmux-hub.log` notes actions (open,
  new, send, kill) and, for "send", how many characters were typed, never the text.
- **Closing needs a typed confirmation.** `k` asks you to type the session name again.
- Session names are restricted to letters, digits, `.`, `_`, `-`. Preset commands run
  through your own login shell, so only put commands you trust in the presets file.

## Uninstall

```sh
./install.sh --uninstall
# or: curl -fsSL https://raw.githubusercontent.com/Dhruvanta-Systems/tmux-hub/main/install.sh | bash -s -- --uninstall
```

This removes the binary, the assets and, on WSL, the Windows Terminal fragment and
Start-menu shortcut. Your presets file and log are left alone.

## License

Apache License 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE). If you redistribute
tmux-hub or a modified version, keep the NOTICE file (it credits Dhruvanta Systems).
Versions published before this change remain available under the MIT licence they were
released with.
