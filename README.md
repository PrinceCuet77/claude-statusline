# Claude Code Status Line (See Your Context Usage at a Glance)

A drop-in custom status line for [Claude Code](https://claude.com/product/claude-code) that
shows your model, a live context-usage bar, token count, and git branch - in **every**
project you open, not just one repo.

```
Sonnet 5 | [##··························] 7% | 77k/1000k | 5h - 24% (2h 14m left) | 7d - 41% (3d 3h left) | main
```

Claude Code's default status line doesn't show context usage at all. This one does, and it
survives `/compact` without flashing a misleading `0%`. If you're on a Claude.ai Pro/Max plan,
it also shows how much of your usage limits you've used and when each one resets.

## What you get

| Segment               | Example                          | Meaning                                                                                      |
| --------------------- | -------------------------------- | -------------------------------------------------------------------------------------------- |
| Model                 | `Sonnet 5`                       | `model.display_name`, with any `(…)` suffix (e.g. `(1M context)`) stripped                   |
| Progress bar          | `[##··························]` | 28 chars wide; `#` = filled, `·` = empty, scaled to used %                                   |
| Used percent          | `7%`                             | Claude Code's own `context_window.used_percentage` (authoritative)                           |
| Tokens / window       | `77k/1000k`                      | Current context occupancy vs. the model's context-window size, in `k`                        |
| 5-hour usage limit    | `5h - 24% (2h 14m left)`         | `rate_limits.five_hour` — % of your rolling 5-hour session limit used, plus time until reset |
| Weekly usage limit    | `7d - 41% (3d 3h left)`          | `rate_limits.seven_day` — % of your weekly limit used, plus time until reset                 |
| Git branch / worktree | `main`                           | Current branch; shows `wt:<name> (branch)` inside a git worktree                             |

### About the usage-limit segments

Claude Code exposes two rolling usage windows for Claude.ai Pro/Max subscribers — a short
**5-hour** session window and a **weekly (7-day)** window. There's no separate calendar
"daily" limit; the 5-hour window is the closest thing to it, so that's what `5h` shows.

Both segments only appear when Claude Code reports them, which requires:

- A Claude.ai Pro or Max subscription (API/console-billed usage doesn't have these limits).
- At least one API response already sent in the current session (they're absent until then).

If you're on a different plan, or haven't sent a message yet, these segments are simply
omitted — the rest of the status line displays as normal.

### How the usage-limit numbers update

Claude Code re-sends the full status-line JSON - including `rate_limits` - every time it
re-renders the status line, which happens after each turn/response. So the `5h`/`7d`
percentages and their countdowns refresh automatically as you use Claude Code; there's
nothing to run or refresh by hand.

Two things worth knowing:

- **The percentages only change on an actual API response.** The status line doesn't poll
  a separate endpoint - it just displays whatever `rate_limits` Claude Code included in its
  last render. If you're idle, the `%` values stay frozen even though the "time left"
  countdown is, in principle, still ticking down.
- **To make the countdown tick while you're idle** (not actively chatting), add a
  `refreshInterval` to the `statusLine` block in `~/.claude/settings.json`:

  ```json
  "statusLine": {
    "type": "command",
    "command": "~/.claude/statusline-command.sh",
    "refreshInterval": 30
  }
  ```

  This re-runs the script every 30 seconds regardless of activity, so the displayed
  "time left" stays current between messages. It doesn't fetch a new `%` from anywhere - it
  just re-renders more often with whatever `rate_limits` snapshot Claude Code last gave the
  script.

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
├── uninstall.sh           # One-command uninstaller (all OSes)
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

### Already installed? Updating to a new version of this script

Re-run the same command:

```bash
bash install.sh
```

It overwrites `~/.claude/statusline-command.sh` with the latest stock version (from this repo)
and re-merges the `statusLine` key into `~/.claude/settings.json`, so any new feature - like
the usage-limit segments below - shows up on the next status-line render. No restart needed.

**If you've customized `~/.claude/statusline-command.sh` directly:** re-running `install.sh`
overwrites those customizations with the stock script. Either re-apply your edits after
updating, or - to only add the usage-limit feature without touching anything else you've
changed - copy the block below into your installed script, right before the `# Git branch /
worktree info` comment:

<details>
<summary>Usage-limit block to paste manually</summary>

```bash
# Claude.ai usage-limit windows (Pro/Max subscribers only; absent on other
# plans, and before the session's first API response). Claude Code exposes
# two rolling windows, not a calendar "daily" one: "5h" is the short session
# limit, "7d" is the weekly limit. Each carries a used_percentage and a
# resets_at (Unix epoch seconds) that we turn into a "time left" countdown.
fmt_remaining() {
  local secs=$1
  [ "$secs" -lt 0 ] 2>/dev/null && secs=0
  local days=$(( secs / 86400 ))
  local hours=$(( (secs % 86400) / 3600 ))
  local mins=$(( (secs % 3600) / 60 ))
  if [ "$days" -gt 0 ]; then
    echo "${days}d ${hours}h"
  elif [ "$hours" -gt 0 ]; then
    echo "${hours}h ${mins}m"
  else
    echo "${mins}m"
  fi
}

now_epoch=$(date +%s)
limit_segments=()

five_hour_pct=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
if [ -n "$five_hour_pct" ]; then
  five_hour_pct=$(awk "BEGIN {printf \"%.0f\", $five_hour_pct}")
  seg="5h - ${five_hour_pct}%"
  five_hour_reset=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')
  if [ -n "$five_hour_reset" ]; then
    seg="${seg} ($(fmt_remaining $(( five_hour_reset - now_epoch ))) left)"
  fi
  limit_segments+=("$seg")
fi

seven_day_pct=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')
if [ -n "$seven_day_pct" ]; then
  seven_day_pct=$(awk "BEGIN {printf \"%.0f\", $seven_day_pct}")
  seg="7d - ${seven_day_pct}%"
  seven_day_reset=$(echo "$input" | jq -r '.rate_limits.seven_day.resets_at // empty')
  if [ -n "$seven_day_reset" ]; then
    seg="${seg} ($(fmt_remaining $(( seven_day_reset - now_epoch ))) left)"
  fi
  limit_segments+=("$seg")
fi

if [ "${#limit_segments[@]}" -gt 0 ]; then
  status="${status} | $(printf '%s | ' "${limit_segments[@]}")"
  status="${status% | }"
fi
```

</details>

## Verify it works without launching Claude Code

Pipe a mock of the JSON Claude Code feeds the script on stdin:

```bash
echo '{"session_id":"demo","cwd":"'"$PWD"'","model":{"display_name":"Sonnet 5 (1M context)"},"context_window":{"context_window_size":1000000,"used_percentage":7,"current_usage":{"input_tokens":2,"output_tokens":172,"cache_creation_input_tokens":1435,"cache_read_input_tokens":75595}}}' \
  | ~/.claude/statusline-command.sh
# => Sonnet 5 | [##··························] 7% | 77k/1000k | <your current branch>
```

To see the usage-limit segments, include a `rate_limits` object (this is what Claude Code
sends for Pro/Max subscribers after the session's first API response):

```bash
echo '{"session_id":"demo","cwd":"'"$PWD"'","model":{"display_name":"Sonnet 5 (1M context)"},"context_window":{"context_window_size":1000000,"used_percentage":7,"current_usage":{"input_tokens":2,"output_tokens":172,"cache_creation_input_tokens":1435,"cache_read_input_tokens":75595}},"rate_limits":{"five_hour":{"used_percentage":23.5,"resets_at":'"$(($(date +%s)+8040))"'},"seven_day":{"used_percentage":41.2,"resets_at":'"$(($(date +%s)+271800))"'}}}' \
  | ~/.claude/statusline-command.sh
# => Sonnet 5 | [##··························] 7% | 77k/1000k | 5h - 24% (2h 14m left) | 7d - 41% (3d 3h left) | <your current branch>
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
- **Disabling the usage-limit segments:** delete (or comment out) the block starting at
  `# Claude.ai usage-limit windows` and ending at the `fi` right before `# Git branch /
worktree info`.
- **Time-left format:** tweak `fmt_remaining()` - it currently renders `<d>d<h>h`,
  `<h>h<m>m`, or `<m>m` depending on how much time is left.
- **Other fields available:** the status-line payload also carries `cost.*` (session spend,
  lines added/removed), `workspace.*` (repo host/owner/name), `pr.*`, and more. This script
  doesn't use them, but they're there if you want to extend it further. Full schema:
  [Claude Code status line docs](https://code.claude.com/docs/en/statusline.md).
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
- **No `5h`/`7d` segments showing up:** these need a Claude.ai **Pro or Max** subscription
  (they don't exist for API/console-billed usage) and at least one completed API response in
  the current session - they're absent on a brand-new session until your first message gets a
  response. If you're on a qualifying plan and mid-session, confirm you're running the
  latest script (see [Already installed? Updating](#already-installed-updating-to-a-new-version-of-this-script)).

## Uninstall

One file, one command - same pattern as install:

```bash
bash uninstall.sh
```

It:

1. Removes the `statusLine` key from `~/.claude/settings.json` - but **only** if it's still
   pointing at `~/.claude/statusline-command.sh` (backing up `settings.json` first). If you've
   since repointed `statusLine` at something else, it leaves `settings.json` alone.
2. Removes `~/.claude/statusline-command.sh`.
3. Clears this tool's sticky-cache files from `/tmp`.

Safe to run even if you never installed it, or already uninstalled it - it just reports
there's nothing to do. Claude Code falls back to its default status line on the next render
after uninstalling. No restart needed.

## Cache files

The sticky cache writes one small file per session under `/tmp`
(`/tmp/claude-statusline-<session_id>.cache`). They're harmless, get cleared on reboot, and
can be deleted anytime with `rm /tmp/claude-statusline-*.cache` - or by running
`bash uninstall.sh`, which clears them along with everything else.

## Author

Both `install.sh` and `uninstall.sh` print this at the end of the run:

```
+----------------------------------------------------------------+
| Author     : Rezoan Shakil Prince                              |
| Profession : Senior Software Engineer, BJIT Ltd.               |
| Portfolio  : https://princecuet77.github.io/                   |
| GitHub     : https://github.com/PrinceCuet77                   |
| LinkedIn   : https://www.linkedin.com/in/rezoan-shakil-prince/ |
+----------------------------------------------------------------+
```

- Portfolio: [princecuet77.github.io](https://princecuet77.github.io/)
- GitHub: [@PrinceCuet77](https://github.com/PrinceCuet77)
- LinkedIn: [rezoan-shakil-prince](https://www.linkedin.com/in/rezoan-shakil-prince/)
