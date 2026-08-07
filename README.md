# Claude Code Status Line

A drop-in custom status line for [Claude Code](https://claude.com/product/claude-code) that shows
your model, live context usage, daily and weekly usage limits with reset countdowns, and git branch —
in **every** project you open, not just one repo.

```
Sonnet 5 | [##··························] 7% | 77k/1000k | 5h - 24% (2h 14m left) | 7d - 41% (3d 3h left) | main
```

Claude Code's default status line doesn't show context usage at all. This one does, survives
`/compact` without flashing a misleading `0%`, and — on Claude.ai Pro/Max plans — tells you how much
of your rate limits you've burned and when each window resets.

---

## Contents

- [Claude Code Status Line](#claude-code-status-line)
  - [Contents](#contents)
  - [What you get](#what-you-get)
    - [A note on "daily" limits](#a-note-on-daily-limits)
  - [Requirements](#requirements)
  - [Install](#install)
  - [Update](#update)
  - [Uninstall](#uninstall)
  - [How it works](#how-it-works)
  - [Behavior reference](#behavior-reference)
  - [Verify without launching Claude Code](#verify-without-launching-claude-code)
  - [Customization](#customization)
  - [Troubleshooting](#troubleshooting)
  - [Author](#author)
  - [License](#license)

---

## What you get

| Segment         | Example                          | Meaning                                                                                   |
| --------------- | -------------------------------- | ----------------------------------------------------------------------------------------- |
| Model           | `Sonnet 5`                       | `model.display_name`, with any `(…)` suffix (e.g. `(1M context)`) stripped                |
| Progress bar    | `[##··························]` | 28 chars wide; `#` filled, `·` empty, scaled to used %                                    |
| Context used    | `7%`                             | Claude Code's own `context_window.used_percentage` (authoritative)                        |
| Tokens / window | `77k/1000k`                      | Current context occupancy vs. the model's context-window size                             |
| 5-hour limit    | `5h - 24% (2h 14m left)`         | `rate_limits.five_hour` — % of the rolling 5-hour window used, and time to reset          |
| Weekly limit    | `7d - 41% (3d 3h left)`          | `rate_limits.seven_day` — % of the weekly window used, and time to reset                  |
| Git branch      | `main`                           | Current branch; `wt:<name> (branch)` inside a git worktree; `detached` on a detached HEAD |

Segments are omitted rather than faked when their data isn't available — a non-git directory drops
the branch segment, and a plan without rate limits drops both limit segments.

### A note on "daily" limits

Claude Code exposes two **rolling** windows, not a calendar-day one: a short **5-hour** session
window (`5h`) and a **weekly** 7-day window (`7d`). The 5-hour window is the closest thing to a
daily limit, which is what `5h` reports.

Both segments require a **Claude.ai Pro or Max subscription** (API/console-billed usage has no such
limits) and **at least one completed API response** in the current session — Claude Code omits
`rate_limits` entirely until then.

---

## Requirements

`bash`, `awk`, `git`, and `jq`. **The installer checks for all four** and prints the exact install
command for your OS if any are missing, so there's nothing to verify up front.

<details>
<summary><strong>macOS</strong></summary>

`bash`, `awk`, and `git` are preinstalled. For `jq`: `brew install jq`.

</details>

<details>
<summary><strong>Linux</strong></summary>

`bash`, `awk`, and `git` are preinstalled on virtually every distro. For `jq`:

```bash
sudo apt-get install jq   # Debian/Ubuntu
sudo dnf install jq       # Fedora
sudo pacman -S jq         # Arch
```

</details>

<details>
<summary><strong>Windows</strong></summary>

Claude Code runs status-line commands through **Git Bash** when it's installed and falls back to
PowerShell otherwise. This script needs Bash, so install
[Git for Windows](https://git-scm.com/download/win) (it ships `bash`, `awk`, and `git` together).
For `jq`: `winget install jqlang.jq` (or `choco install jq` / `scoop install jq`).

Alternatively run everything inside **WSL** and follow the Linux instructions.

Run all commands from a **Git Bash** or **WSL** terminal — not `cmd.exe`, not plain PowerShell, and
not by double-clicking the `.sh` file.

</details>

---

## Install

```bash
git clone https://github.com/PrinceCuet77/claude-statusline.git
cd claude-statusline
bash install.sh
```

<details>
<summary>One-liner (no clone)</summary>

```bash
curl -fsSL https://raw.githubusercontent.com/PrinceCuet77/claude-statusline/main/install.sh | bash
```

Piping a remote script into `bash` runs it unread — [review the
source](https://github.com/PrinceCuet77/claude-statusline/blob/main/install.sh) first if you'd
rather not.

</details>

The installer:

1. Checks for `bash`, `awk`, `git`, and `jq`, with OS-specific install hints for anything missing.
2. Writes `~/.claude/statusline-command.sh` and makes it executable.
3. **Merges** the `statusLine` key into `~/.claude/settings.json`, preserving your other settings and
   backing the file up to `settings.json.bak.<timestamp>` first. Creates the file if absent.

Everything lands in `~/.claude/`, so it applies to **every** Claude Code session in every project.
Takes effect on the next status-line render — no restart needed. Safe to run repeatedly.

If `settings.json` exists but isn't valid JSON, the installer refuses to touch it and prints the key
for you to add manually.

---

## Update

Re-run the installer. It overwrites `~/.claude/statusline-command.sh` with the current version and
re-merges the settings key:

```bash
git pull && bash install.sh
```

> **If you've edited `~/.claude/statusline-command.sh` yourself,** re-running the installer replaces
> those edits. Back the file up first, or copy just the block you want out of
> [`statusline-command.sh`](statusline-command.sh) into your customized copy.

---

## Uninstall

```bash
bash uninstall.sh
```

It removes the `statusLine` key from `~/.claude/settings.json` (backing the file up first), deletes
`~/.claude/statusline-command.sh`, and clears the cache files from `/tmp`.

Two safeguards: it leaves `settings.json` alone if `statusLine` no longer points at this script (so
it won't clobber a different status line you've since configured), and it's safe to run when nothing
is installed. Claude Code reverts to its default status line on the next render.

---

## How it works

Claude Code pipes a JSON payload describing the session to the script on stdin, then renders
whatever the script prints on stdout. Full schema:
[status line docs](https://code.claude.com/docs/en/statusline.md).

**Refresh cadence.** The payload is re-sent on every status-line render, which happens after each
turn. Usage percentages and countdowns therefore update on their own as you work — nothing to run by
hand. The `%` values only change when a new API response arrives; the script reads Claude Code's
last payload and never polls a separate endpoint.

To keep countdowns ticking while you're idle, add a `refreshInterval` (seconds) to
`~/.claude/settings.json`:

```json
{
  "statusLine": {
    "type": "command",
    "command": "~/.claude/statusline-command.sh",
    "refreshInterval": 30
  }
}
```

This re-renders on a timer rather than only on turn events. It doesn't fetch fresh percentages — it
just re-displays the latest payload with a recomputed countdown.

**Why it doesn't flash `0%` after `/compact`.** Right after a compaction — and before a session's
first API call — Claude Code reports `context_window.current_usage` as `null`, because no request has
gone out since. A naive script reads that as `0` and flashes `0% | 0/1000k` for one render.

This script is **sticky**: every render with real data caches its reading to
`/tmp/claude-statusline-<session_id>.cache`, and a render that comes back empty reuses the last real
reading instead of dropping to zero. One small file per session; harmless, cleared on reboot, and
removable anytime with `rm /tmp/claude-statusline-*.cache` or by running `uninstall.sh`.

---

## Behavior reference

How the script handles the payload's rough edges. All of these are covered by the test commands in
[Verify without launching Claude Code](#verify-without-launching-claude-code).

| Situation                                                            | Behavior                                                                                                                        |
| -------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| `rate_limits` absent (non-Pro/Max, or before the first API response) | Both limit segments omitted                                                                                                     |
| Only one window present                                              | That window shown; the other omitted                                                                                            |
| `used_percentage` is `0`                                             | Shown as `0%`, not dropped                                                                                                      |
| `resets_at` present, `used_percentage` absent                        | Segment omitted — a countdown with no number isn't useful                                                                       |
| `used_percentage` present, `resets_at` absent                        | Percentage shown without a countdown                                                                                            |
| **Window already past `resets_at`**                                  | Reported as `0% (let's start)` — the window has rolled over, so the payload's stale number describes a window that no longer exists |
| Rate-limit `%` outside 0–100                                         | Clamped to `0`/`100`                                                                                                            |
| Fractional values (`23.5%`, float `resets_at`)                       | Rounded for display; arithmetic goes through `awk` so floats can't break it                                                     |
| `context_window.current_usage` is `null` (post-`/compact`)           | Last cached reading reused                                                                                                      |
| Brand-new session, no cache yet                                      | Honest `0%` until the first turn completes                                                                                      |
| Cache file truncated or corrupted                                    | Ignored; falls back to live values                                                                                              |
| `used_percentage` `null` or absent                                   | Derived from token counts vs. window size                                                                                       |
| Context `%` outside 0–100, or window size `0`                        | Clamped; division guarded                                                                                                       |
| Strings where numbers belong                                         | Discarded in favor of defaults                                                                                                  |
| `model.display_name` absent                                          | Shows `Unknown`                                                                                                                 |
| `cwd` absent, non-git, or nonexistent                                | Falls back to the process CWD; branch segment omitted outside a repo                                                            |
| Detached HEAD / git worktree                                         | `detached` / `wt:<name> (branch)`                                                                                               |
| Empty, malformed, or non-object stdin                                | Prints nothing — no half-built line, no leaked shell errors                                                                     |

**Clock dependency:** countdowns and the rolled-over check compare `resets_at` against your system
clock. A significantly skewed clock will skew both.

---

## Verify without launching Claude Code

Pipe a mock payload straight into the installed script:

```bash
echo '{"session_id":"demo","cwd":"'"$PWD"'","model":{"display_name":"Sonnet 5 (1M context)"},"context_window":{"context_window_size":1000000,"used_percentage":7,"current_usage":{"input_tokens":2,"output_tokens":172,"cache_creation_input_tokens":1435,"cache_read_input_tokens":75595}}}' \
  | ~/.claude/statusline-command.sh
# => Sonnet 5 | [##··························] 7% | 77k/1000k | <your branch>
```

<details>
<summary>With usage limits</summary>

```bash
echo '{"session_id":"demo","cwd":"'"$PWD"'","model":{"display_name":"Sonnet 5 (1M context)"},"context_window":{"context_window_size":1000000,"used_percentage":7,"current_usage":{"input_tokens":2,"output_tokens":172,"cache_creation_input_tokens":1435,"cache_read_input_tokens":75595}},"rate_limits":{"five_hour":{"used_percentage":23.5,"resets_at":'"$(($(date +%s)+8040))"'},"seven_day":{"used_percentage":41.2,"resets_at":'"$(($(date +%s)+271800))"'}}}' \
  | ~/.claude/statusline-command.sh
# => Sonnet 5 | [##·······] 7% | 77k/1000k | 5h - 24% (2h 14m left) | 7d - 41% (3d 3h left) | <your branch>
```

</details>

<details>
<summary>Sticky cache (no <code>0%</code> flash)</summary>

Run the first command above to populate the cache, then replay the same `session_id` with null
usage. It should still report `7% | 77k`:

```bash
echo '{"session_id":"demo","cwd":"'"$PWD"'","model":{"display_name":"Sonnet 5"},"context_window":{"context_window_size":1000000,"used_percentage":null,"current_usage":null}}' \
  | ~/.claude/statusline-command.sh
# => Sonnet 5 | [##··························] 7% | 77k/1000k | <your branch>
```

</details>

<details>
<summary>A window that has already reset</summary>

```bash
echo '{"session_id":"demo2","cwd":"'"$PWD"'","model":{"display_name":"Sonnet 5"},"context_window":{"context_window_size":200000,"used_percentage":10,"current_usage":{"input_tokens":100,"output_tokens":50,"cache_creation_input_tokens":0,"cache_read_input_tokens":0}},"rate_limits":{"five_hour":{"used_percentage":99,"resets_at":'"$(($(date +%s)-7200))"'}}}' \
  | ~/.claude/statusline-command.sh
# => ... | 5h - 0% (let's start) | <your branch>     (not the stale 99%)
```

</details>

---

## Customization

Edit `~/.claude/statusline-command.sh` directly — changes take effect on the next render.

| Change                        | How                                                                          |
| ----------------------------- | ---------------------------------------------------------------------------- |
| Bar width                     | `bar_width=28`                                                               |
| Fill glyphs                   | The `#` and `·` in the two `for` loops that build `bar`                      |
| Countdown format              | `fmt_remaining()` — currently `<d>d <h>h`, `<h>h <m>m`, or `<m>m`            |
| Rolled-over window label      | `reset_label="let's start"` — shown once a window resets                     |
| Drop the usage-limit segments | Delete the `add_limit_segment "5h" …` / `"7d" …` calls                       |
| Extra padding / timer         | `padding` and `refreshInterval` in the `statusLine` block of `settings.json` |

**Other payload fields** you can extend with: `cost.*` (session spend, lines changed),
`workspace.*` (repo host/owner/name), `pr.*`, `version`, `output_style.*`, and more — see the
[status line docs](https://code.claude.com/docs/en/statusline.md).

**Status line vs. `/context`:** these differ by a few points on purpose. The bar reports the real
billed context window (cache tokens included, straight from `used_percentage`); `/context` is the
client's estimate of message _composition_. They track closely but measure different things.

---

## Troubleshooting

**Still seeing the default status line.** Confirm `~/.claude/settings.json` has a `statusLine` key
pointing at `~/.claude/statusline-command.sh` (the installer prints what it wrote). Restart Claude
Code if it doesn't pick up.

**Status line is blank.** The script prints nothing when handed malformed input. Test it directly
with the [verify command](#verify-without-launching-claude-code) — if that works, the payload is the
problem, not the script.

**No `5h`/`7d` segments.** They need a Claude.ai **Pro or Max** plan and at least one completed API
response in the session — a brand-new session won't show them until your first message gets a reply.
On a qualifying plan mid-session, confirm you're on the current script via [Update](#update).

**A project shows an older/different status line.** A project-level `.claude/settings.json` overrides
the global one. Check for a `statusLine` key in the project's own settings.

**`install.sh` reports missing tools.** It names them and the install command for your OS. Install
them and re-run.

**`settings.json exists but isn't valid JSON`.** The installer won't modify a broken file — it prints
the key for you to add. A trailing comma or missing brace is the usual cause.

**Windows: `bash: command not found`, or nothing happens on double-click.** Run it from **Git Bash**
or **WSL**, not `cmd.exe`/PowerShell/File Explorer.

**Windows: `$'\r': command not found`, or the installed script looks garbled.** `install.sh` has CRLF
line endings, which breaks the embedded heredoc. Fix with `dos2unix install.sh` or
`sed -i 's/\r$//' install.sh`, then check `git config core.autocrlf` if it recurs.

---

## Author

- Rezoan Shakil Prince
- Senior Software Engineer, BJIT Ltd
- Portfolio: [princecuet77.github.io](https://princecuet77.github.io/)
- GitHub: [@PrinceCuet77](https://github.com/PrinceCuet77)
- LinkedIn: [rezoan-shakil-prince](https://www.linkedin.com/in/rezoan-shakil-prince/)

---

## License

[MIT](LICENSE) © Rezoan Shakil Prince
