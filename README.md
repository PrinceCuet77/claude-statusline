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

- [What you get](#what-you-get)
  - [Colors](#colors)
  - [It fits your terminal](#it-fits-your-terminal)
  - [A note on "daily" limits](#a-note-on-daily-limits)
- [Requirements](#requirements)
- [Install](#install)
- [Update](#update)
- [Uninstall](#uninstall)
- [How it works](#how-it-works)
- [Behavior reference](#behavior-reference)
- [Verify without launching Claude Code](#verify-without-launching-claude-code)
- [Customization](#customization)
- [Repository layout](#repository-layout)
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

### Colors

The context meter and each usage meter shift **green → yellow → red** as they fill, so "am I near a
limit?" is answerable without reading the digits. Context turns yellow at 70% and red at 90%; the
usage meters turn earlier — yellow at 60%, red at 85% — because unlike context, you can't `/compact`
your way out of a rate limit.

Colors honor [`NO_COLOR`](https://no-color.org/) and `TERM=dumb`, and `CLICOLOR_FORCE` overrides both.
All four thresholds and all three colors are configurable, and `COLOR_MODE=never` turns them off
entirely — see [Customization](#customization).

### It fits your terminal

Claude Code exports `COLUMNS`, and the line shortens itself to fit rather than being truncated from
the right. Segments are dropped in order of redundancy: the bar restates the `%` sitting next to it,
and `77k/1000k` restates it against a constant — so those go first, while the branch, the context `%`
and the usage `%`s survive to the very narrowest widths.

```
124 cols  Sonnet 5 | [##··························] 7% | 77k/1000k | 5h - 24% (2h 14m left) | 7d - 41% (3d 3h left) | main
100 cols  Sonnet 5 | [#···············] 7% | 77k/1000k | 5h - 24% (2h14m) | 7d - 41% (3d3h) | main
 81 cols  Sonnet 5 | 7% | 77k/1000k | 5h - 24% (2h14m) | 7d - 41% (3d3h) | main
 57 cols  Sonnet 5 | 7% | 5h - 24% | 7d - 41% | main
 39 cols  7% | 5h - 24% | main
 30 cols  7% | main
```

The full line needs 124 columns (112 for the line plus `RESERVE_COLUMNS`); below that it starts
shedding.

On Claude Code older than v2.1.153 `COLUMNS` isn't set; the line then renders at full length exactly
as it always has. Set `LAYOUT` to pin a fixed size, or `ASSUME_COLUMNS` to pin a width.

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
3. Writes `~/.claude/statusline.conf.default` (the current defaults, for reference) and creates
   `~/.claude/statusline.conf` **only if it doesn't already exist**.
4. **Merges** the `statusLine` key into `~/.claude/settings.json`, preserving your other settings and
   backing the file up to `settings.json.bak.<timestamp>` first. Creates the file if absent.

Everything lands in `~/.claude/`, so it applies to **every** Claude Code session in every project.
Takes effect on the next status-line render — no restart needed. Safe to run repeatedly.

If `settings.json` exists but isn't valid JSON, the installer refuses to touch it and prints the key
for you to add manually.

---

## Update

Re-run the installer. It refreshes `~/.claude/statusline-command.sh` and re-merges the settings key:

```bash
git pull && bash install.sh
```

**Your `~/.claude/statusline.conf` is never overwritten**, so customizations survive updates. After
one, `diff` it against the refreshed `~/.claude/statusline.conf.default` to see what's new.

> Settings belong in `statusline.conf`, not in the script — the installer *does* replace
> `statusline-command.sh` wholesale. See [Customization](#customization) for what's configurable.

---

## Uninstall

```bash
bash uninstall.sh            # keeps your statusline.conf
bash uninstall.sh --purge    # deletes it too
```

It removes the `statusLine` key from `~/.claude/settings.json` (backing the file up first), deletes
`~/.claude/statusline-command.sh` and `statusline.conf.default`, and clears the cache files from
`/tmp`.

Three safeguards: **your `statusline.conf` survives** unless you pass `--purge`; `settings.json` is
left alone if `statusLine` no longer points at this script (so it won't clobber a different status
line you've since configured); and it's safe to run when nothing is installed. Claude Code reverts to
its default status line on the next render.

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
just re-displays the latest payload with a recomputed countdown. Re-running a local shell script
costs nothing against your limits, so `refreshInterval` can never start or extend a usage window. If
you *do* see a fresh `5h` window open while you sit idle, something else made the request — see
[A new `5h` window starts even though I never sent a message](#phantom-5h-window), or
[`let's start` flips to a countdown the moment I open a project](#window-opened-elsewhere) when the
countdown appears already part-spent.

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
| Branch longer than `GIT_MAX_WIDTH`                                   | Worktree decoration dropped first, then truncated with `…` — never at the cost of another segment                               |
| Empty, malformed, or non-object stdin                                | Prints nothing — no half-built line, no leaked shell errors                                                                     |
| `COLUMNS` unset (Claude Code < v2.1.153)                             | Full-length line, exactly as before width awareness existed                                                                     |
| `COLUMNS` is `0`, negative, or non-numeric                           | Treated as unset                                                                                                               |
| Config file absent, unreadable, or empty                             | Built-in defaults                                                                                                              |
| Config has a syntax error, or a bad value for one key                | That key falls back on its own; the rest of the file still applies                                                             |
| Config contains `echo` / `set -euo pipefail`                         | Output can't reach the status line; shell options are reset after sourcing                                                      |
| Config saved with CRLF line endings                                  | Carriage returns stripped, so values still apply                                                                               |
| Terminal doesn't support color                                       | `NO_COLOR` or `TERM=dumb` → plain text, byte-identical to the uncolored line                                                    |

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

<details>
<summary>Width degradation and colors</summary>

`COLUMNS` is respected when set, so you can watch the ladder without resizing anything:

```bash
P='{"session_id":"demo","cwd":"'"$PWD"'","model":{"display_name":"Sonnet 5 (1M context)"},"context_window":{"context_window_size":1000000,"used_percentage":7,"current_usage":{"input_tokens":2,"output_tokens":172,"cache_creation_input_tokens":1435,"cache_read_input_tokens":75595}},"rate_limits":{"five_hour":{"used_percentage":23.5,"resets_at":'"$(($(date +%s)+8040))"'},"seven_day":{"used_percentage":41.2,"resets_at":'"$(($(date +%s)+271800))"'}}}'

for c in 124 100 81 57 39 30; do
  printf '%-4s ' "$c"
  COLUMNS=$c NO_COLOR=1 bash -c 'echo "$1" | ~/.claude/statusline-command.sh' _ "$P"
done
```

`STATUSLINE_DEBUG=1` prints the chosen level, the column budget and each segment's width to stderr,
plus each usage window's start and reset in local time — the start is `resets_at` minus the window
length, which is what you match against a transcript to find the request that opened it:

```bash
COLUMNS=80 STATUSLINE_DEBUG=1 bash -c 'echo "$1" | ~/.claude/statusline-command.sh' _ "$P"
# statusline: level=5 budget=68 line_w=57 parts=5 widths=8 2 16 15 4
# statusline: windows: 5h=[start 2026-08-11 18:50:00 reset 2026-08-11 23:50:00] 7d=absent
```

Both lines go to stderr, so they never reach the rendered status line. See
[`let's start` flips to a countdown](#window-opened-elsewhere) for what to do with the window start.

</details>

---

## Customization

Edit **`~/.claude/statusline.conf`** — not the script. The installer creates it on first run and
**never overwrites it**, so your settings survive every update. Changes take effect on the next
render; there's nothing to reload.

| Setting | Default | What it does |
| --- | --- | --- |
| `COLOR_MODE` | `auto` | `auto` / `always` / `never` |
| `COLOR_OK`, `COLOR_WARN`, `COLOR_CRIT` | `32`, `33`, `1;31` | SGR parameters (digits and `;` only) |
| `CTX_WARN`, `CTX_CRIT` | `70`, `90` | Where the context meter turns yellow, then red |
| `LIMIT_WARN`, `LIMIT_CRIT` | `60`, `85` | Same for the `5h`/`7d` meters |
| `RESERVE_COLUMNS` | `12` | Columns held back for Claude Code's own notifications |
| `ASSUME_COLUMNS` | *(empty)* | Pin a width instead of trusting `COLUMNS` |
| `GIT_MAX_WIDTH` | `24` | Longest the git segment gets before it's shortened |
| `LAYOUT` | `auto` | `auto` / `full` / `compact` / `minimal` |
| `BAR_WIDTH`, `BAR_FILL`, `BAR_EMPTY` | `28`, `#`, `·` | Bar size and glyphs |
| `SEPARATOR` | `" \| "` | Between segments (ASCII recommended — see below) |
| `RESET_LABEL` | `let's start` | Shown once a usage window has rolled over |
| `LABEL_FIVE_HOUR`, `LABEL_SEVEN_DAY` | `5h`, `7d` | Window labels |
| `SHOW_MODEL`, `SHOW_BAR`, `SHOW_TOKENS`, `SHOW_LIMITS`, `SHOW_GIT` | `true` | Turn whole segments off |

`~/.claude/statusline.conf.default` is rewritten on every install with the current defaults — after
an update, `diff` your config against it to see what's new.

Two things worth knowing, both documented in the file's own header:

- **The config is sourced by bash**, so treat it like `~/.bashrc`: assignments only, and nothing you
  don't trust. Anyone who can write that file can already run code as you, so a "safe parser" would
  buy nothing; a bad *value* falls back silently, but a bare `exit` blanks the line.
- **Use ASCII for `SEPARATOR` and the labels.** Wide/CJK/emoji glyphs measure as one column but
  render as two, which can make the line wrap.

`padding` and `refreshInterval` live in the `statusLine` block of `settings.json`, not here.

**Other payload fields** you can extend with: `cost.*` (session spend, lines changed),
`workspace.*` (repo host/owner/name), `pr.*`, `version`, `output_style.*`, and more — see the
[status line docs](https://code.claude.com/docs/en/statusline.md).

**Status line vs. `/context`:** these differ by a few points on purpose. The bar reports the real
billed context window (cache tokens included, straight from `used_percentage`); `/context` is the
client's estimate of message _composition_. They track closely but measure different things.

---

## Repository layout

```
claude-statusline/
├── README.md                 # This file
├── LICENSE                   # MIT
├── install.sh                # One-command installer (self-contained)
├── uninstall.sh              # One-command uninstaller
├── statusline-command.sh     # The status line itself
├── statusline.conf.example   # Default settings, shipped as statusline.conf
└── tools/
    └── sync-install.sh       # Regenerates install.sh's embedded copies
```

`install.sh` has to be self-contained so `curl … | bash` works, which means it embeds copies of
`statusline-command.sh` and `statusline.conf.example` in heredocs. Those copies are **generated, not
hand-maintained** — after editing either source file, run:

```bash
bash tools/sync-install.sh           # regenerate
bash tools/sync-install.sh --check   # exit 1 if out of sync (for CI)
```

---

## Troubleshooting

**Still seeing the default status line.** Confirm `~/.claude/settings.json` has a `statusLine` key
pointing at `~/.claude/statusline-command.sh` (the installer prints what it wrote). Restart Claude
Code if it doesn't pick up.

**Status line is blank.** The script prints nothing when handed malformed input. Test it directly
with the [verify command](#verify-without-launching-claude-code) — if that works, the payload is the
problem, not the script. If the verify command *also* prints nothing, check for a stray `exit` in
`~/.claude/statusline.conf`; temporarily rename that file to rule it out.

**Segments are missing that used to be there.** The line is shortening itself to fit your terminal.
Widen it, lower `RESERVE_COLUMNS`, or set `LAYOUT=full` to disable shrinking. `STATUSLINE_DEBUG=1`
shows the chosen level and budget.

**No colors.** Check `NO_COLOR` isn't set in your environment and `TERM` isn't `dumb`; force them on
with `COLOR_MODE=always` in `~/.claude/statusline.conf`.

**A config change did nothing.** Values are validated and bad ones fall back silently. Confirm the
key name against `~/.claude/statusline.conf.default`, and note booleans must be exactly `true` or
`false`.

**No `5h`/`7d` segments.** They need a Claude.ai **Pro or Max** plan and at least one completed API
response in the session — a brand-new session won't show them until your first message gets a reply.
On a qualifying plan mid-session, confirm you're on the current script via [Update](#update).

<a id="phantom-5h-window"></a>
**A new `5h` window starts even though I never sent a message.** Real, and not this script — the
status line only *reports* `rate_limits`, it never makes an API call of its own (`refreshInterval`
re-runs a local shell script; it cannot consume usage). What starts the window is one of Claude
Code's **background model calls**, which count against your limits like any other request. The usual
culprit is the **session recap** (`away_summary`): return to an idle session — even just to run a
local command like `/model` — and Claude Code spends a Haiku call summarizing what you missed. That
request opens a fresh 5-hour window, and with `refreshInterval` set you watch the countdown start.
The window start also looks rounded down to a 20-minute boundary rather than set to the request
itself — an observed recap at `19:40:13` produced a `resets_at` of `00:40:00`, billing from
`19:40:00`.

Turn the recap off in `/config` → "Session recap", or set it in `~/.claude/settings.json` (a
hand-edited file is read at startup, so restart Claude Code afterwards):

```json
{ "awaySummaryEnabled": false }
```

`CLAUDE_CODE_ENABLE_AWAY_SUMMARY=0` does the same thing from the environment. Two neighbouring
toggles also spend background calls and are worth knowing about if you're guarding a limit:
`promptSuggestionEnabled` (fires while you type, before you ever hit enter) and
`precomputeCompactionEnabled` (compaction summary computed ahead of need).

To confirm what opened a window, look for what Claude Code logged at the boundary — a recap leaves a
`system` entry with no assistant turn before it:

```bash
jq -r 'select(.subtype=="away_summary") | .timestamp + "  " + (.content|tostring)' \
  ~/.claude/projects/*/*.jsonl 2>/dev/null | sort | tail -3
```

Match a recap's timestamp against the window start (`resets_at` minus five hours) and you have your
answer.

<a id="window-opened-elsewhere"></a>
**`let's start` flips to a countdown the moment I open a project or press `Shift+Tab`.** Also real,
also not this script — and usually not Claude Code at all. Two separate things are happening, and
only the first one looks like a cause:

- **`Shift+Tab`, `/model`, opening a project — none of these start a window.** They are local UI
  actions. What they do is force the status line to *re-render*.
- **Claude Code fetches your live `rate_limits` asynchronously, a few seconds after launch.** Until
  that lands, the payload still carries the *previous* window — usually one that already expired,
  which this script honestly reports as `let's start`. The refresh then replaces it with the window
  that was already running, and the countdown appears mid-render. You are seeing the refresh, not a
  start.

The give-away is the arithmetic: the countdown does not begin at `5h 00m`. A window opened by your
keypress would start at five hours; one that reads `4h 47m left` opened **thirteen minutes ago**, and
almost always before Claude Code was even launched.

That matters because **the 5-hour window is account-wide, not per-session**. It is shared by
claude.ai in the browser, Claude Desktop, the Claude in Chrome extension, and *every* Claude Code
instance you have open — check for a second one with `ps -eo pid,lstart,cmd | grep '[c]laude'`. Any
of them can open the window; all of them then report the same countdown.

To find out exactly when it opened, run the status line by hand with `STATUSLINE_DEBUG` set. It
prints each window's start and reset in local time, on stderr, without touching the rendered line:

```bash
STATUSLINE_DEBUG=1 ~/.claude/statusline-command.sh <<'EOF'
{"rate_limits":{"five_hour":{"used_percentage":4,"resets_at":1786470600}}}
EOF
# statusline: windows: 5h=[start 2026-08-11 18:50:00 reset 2026-08-11 23:50:00]
```

Substitute the `resets_at` your own session reports — capture it by adding
`printf '%s' "$input" > /tmp/statusline-payload.json` just after the `input=$(cat)` line, letting one
frame render, then removing it again. Now compare that start time against when Claude Code actually
started:

```bash
ps -eo pid,lstart,cmd | grep '[c]laude'
```

If the window opened *before* every `claude` process, nothing in Claude Code opened it — look at your
browser or the Chrome extension. If it opened *after*, and no prompt of yours lines up with it, it
was a background call: see [the previous entry](#phantom-5h-window) for the toggles that stop them.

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
