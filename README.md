# Claude Code Status Line (See Your Context Usage at a Glance)

A drop-in custom status line for [Claude Code](https://claude.com/product/claude-code) that
shows your model, a live context-usage bar, token count, and git branch - in **every**
project you open, not just one repo.

```
Sonnet 5 | [##··························] 7% | 77k/1000k | main
```

Claude Code's default status line doesn't show context usage at all. This one does, and it
survives `/compact` without flashing a misleading `0%`.

## What you get

| Segment               | Example                          | Meaning                                                                    |
| --------------------- | -------------------------------- | -------------------------------------------------------------------------- |
| Model                 | `Sonnet 5`                       | `model.display_name`, with any `(…)` suffix (e.g. `(1M context)`) stripped |
| Progress bar          | `[##··························]` | 28 chars wide; `#` = filled, `·` = empty, scaled to used %                 |
| Used percent          | `7%`                             | Claude Code's own `context_window.used_percentage` (authoritative)         |
| Tokens / window       | `77k/1000k`                      | Current context occupancy vs. the model's context-window size, in `k`      |
| Git branch / worktree | `main`                           | Current branch; shows `wt:<name> (branch)` inside a git worktree           |

### Why it doesn't flash `0%` after `/compact`

Right after `/compact` - and before a session's first API call - Claude Code reports
`context_window.current_usage` as `null`, because no request has gone out since the
compaction yet. A naive script reads that as `0` and flashes `0% | 0/1000k` for one render.

This script is **sticky**: every render with real data caches its reading to
`/tmp/claude-statusline-<session_id>.cache`. When a render comes back with nothing, it
reuses the last real reading instead of dropping to `0%`. A brand-new session with no cache
yet still honestly shows `0%` until its first turn completes.

## Folder Structure

```
claude-statusline/
├── README.md              # Full setup guide + examples
├── install.sh             # One-command installer (all OSes)
└── statusline-command.sh  # The standalone script (for manual install)
```

## Prerequisites

This installs and runs as Bash, so it needs a Bash-capable shell - built in on macOS/Linux,
and available on Windows via Git Bash or WSL. Claude Code itself is officially supported on
native Windows (10 1809+), macOS, and Linux.

It also needs `bash`, `awk`, `git`, and `jq` - the installer **checks for these itself** and
tells you exactly what's missing and how to install it for your OS, so you don't need to
verify anything up front. If you want to install them ahead of time anyway:

<details>
<summary><strong>macOS</strong></summary>

`bash`, `awk`, `git` are preinstalled. For `jq`: `brew install jq`.

</details>

<details>
<summary><strong>Linux</strong></summary>

`bash`, `awk`, `git` are preinstalled on virtually every distro. For `jq`:
`sudo apt-get install jq` (Debian/Ubuntu) · `sudo dnf install jq` (Fedora) ·
`sudo pacman -S jq` (Arch).

</details>

<details>
<summary><strong>Windows</strong></summary>

Claude Code runs status-line commands through **Git Bash** if it's installed, and falls back
to PowerShell otherwise - this script needs Bash, so install
[Git for Windows](https://git-scm.com/download/win) (it ships `bash`, `awk`, and `git`
together). For `jq`: `winget install jqlang.jq` (or `choco install jq` / `scoop install jq`).

Alternatively, run everything inside **WSL** (Windows Subsystem for Linux) and follow the
Linux instructions above - Claude Code supports that too.

</details>

## Install

One file, one command - works the same way on macOS, Linux, Windows (Git Bash), and WSL:

```bash
bash install.sh
```

That's it. The installer:

1. Checks for `bash`, `awk`, `git`, `jq` and tells you how to install any that are missing,
   for your specific OS.
2. Writes the status-line script to `~/.claude/statusline-command.sh` and makes it
   executable.
3. Adds the `statusLine` key to `~/.claude/settings.json` - **merging** it in if you already
   have settings there (backing up your previous file first), or creating it fresh if you
   don't.

Because everything lands in `~/.claude/` (your home directory, not any one project), this
applies to **every** Claude Code session, in every project or folder you open, on any OS. No
restart needed - it takes effect on the next status-line render. Safe to run more than once
(each `settings.json` update is backed up as `settings.json.bak.<timestamp>`).

**Windows note:** run the two commands above inside a **Git Bash** or **WSL** terminal, not
`cmd.exe` or plain PowerShell - double-clicking a `.sh` file won't run it on Windows.

## Verify it works without launching Claude Code

Pipe a mock of the JSON Claude Code feeds the script on stdin:

```bash
echo '{"session_id":"demo","cwd":"'"$PWD"'","model":{"display_name":"Sonnet 5 (1M context)"},"context_window":{"context_window_size":1000000,"used_percentage":7,"current_usage":{"input_tokens":2,"output_tokens":172,"cache_creation_input_tokens":1435,"cache_read_input_tokens":75595}}}' \
  | ~/.claude/statusline-command.sh
# => Sonnet 5 | [##··························] 7% | 77k/1000k | <your current branch>
```

To confirm the sticky-cache behavior, run that once (it populates the cache), then feed the
same `session_id` with `current_usage` set to `null` - it should still show `7% | 77k`, not
`0%`:

```bash
echo '{"session_id":"demo","cwd":"'"$PWD"'","model":{"display_name":"Sonnet 5"},"context_window":{"context_window_size":1000000,"used_percentage":null,"current_usage":null}}' \
  | ~/.claude/statusline-command.sh
# => Sonnet 5 | [##··························] 7% | 77k/1000k | <your current branch>
```

## Customization

Edit the installed copy directly at `~/.claude/statusline-command.sh` - changes take effect
on the next render, no reinstall needed. (Re-running `install.sh` overwrites this file with
the stock version, so if you've customized it, edit `~/.claude/statusline-command.sh`
in place rather than re-running the installer.)

- **Bar width:** change `bar_width=28` near the bottom of the script.
- **Fill glyphs:** the bar uses `#` (filled) and `·` (empty) - swap them in the two `for` loops.
- **Status line vs. `/context`:** these can differ by a few points on purpose. This bar
  reports the real billed context window (cache tokens included, straight from Claude
  Code's own `used_percentage`); `/context` is the client's estimate of message
  _composition_. They track closely but measure slightly different things.
- **Other fields available:** the status-line payload also carries `cost.*` (session spend,
  lines added/removed), `workspace.*` (repo host/owner/name), `rate_limits.*`, `pr.*`, and
  more. This script doesn't use them, but they're there if you want to extend it. Full
  schema: [Claude Code status line docs](https://code.claude.com/docs/en/statusline.md).
- `settings.json`'s `statusLine` block also supports `"padding"` (int, extra horizontal
  spacing) and `"refreshInterval"` (int, seconds - re-run on a timer instead of only on
  render events).

## Troubleshooting

- **`install.sh` reports missing tools and exits:** it tells you exactly what's missing and
  the install command for your OS (see Prerequisites) - install those, then re-run
  `bash install.sh`.
- **Nothing changed / still see the default status line after installing:** confirm
  `~/.claude/settings.json` has a `statusLine` key pointing at
  `~/.claude/statusline-command.sh` (the installer prints what it wrote - check its output).
  Restart Claude Code if it still doesn't pick it up.
- **Windows: `bash: command not found`, or `install.sh` does nothing when double-clicked:**
  you need to run it from inside a **Git Bash** or **WSL** terminal - `bash install.sh` -
  not `cmd.exe`, plain PowerShell, or File Explorer.
- **Windows: `install.sh` fails with `$'\r': command not found` or the written
  `statusline-command.sh` looks truncated/garbled:** `install.sh` itself has Windows (CRLF)
  line endings, which breaks the heredoc that embeds the script inside it. Convert it first:
  `dos2unix install.sh`, or in Git Bash: `sed -i 's/\r$//' install.sh`. This can happen if
  your editor or `git` auto-converts line endings on checkout - check `git config
core.autocrlf` if it recurs.
- **`settings.json exists but isn't valid JSON` message:** the installer won't touch a
  broken `settings.json` - it prints the `statusLine` key for you to add by hand. Fix the
  JSON first (a trailing comma or missing brace is the usual cause), then re-run the
  installer if you'd rather it do the merge.
- **Branch always shows blank/`detached`:** the script only prints branch info when `cwd` is
  inside a git working tree - expected outside a repo.

## Cache files

The sticky cache writes one small file per session under `/tmp`
(`/tmp/claude-statusline-<session_id>.cache`). They're harmless, get cleared on reboot, and
can be deleted anytime with `rm /tmp/claude-statusline-*.cache`.

## Author

- [Rezoan Shakil Prince](https://princecuet77.github.io/)
- Senior Software Engineer, BJIT Ltd