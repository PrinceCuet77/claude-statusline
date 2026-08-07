#!/bin/bash
# Claude Code custom status line — shows model, context-usage bar, token count,
# Claude.ai usage limits, and git branch/worktree. See README.md for install steps.
#
# Usage: point ~/.claude/settings.json -> statusLine.command at this script's path.
# Requires: bash, awk, git, jq.

input=$(cat)

# Empty, malformed, or non-object input: print nothing rather than a half-built
# status line full of shell errors. Claude Code renders no status line for this
# frame and picks up again on the next one.
[ -n "$input" ] || exit 0
echo "$input" | jq -e 'type == "object"' >/dev/null 2>&1 || exit 0

# One jq pass pulls every field we need, in a fixed order. Each expression
# always emits exactly one line (via `// ""`) so the reads below stay aligned,
# and `numbers` drops non-numeric junk before the defaults apply — so a string
# or null where a number belongs falls back instead of corrupting the math.
fields=$(echo "$input" | jq -r '
  def num(f): (f | numbers);
  (.model.display_name // "Unknown"),
  (num(.context_window.context_window_size) // 200000),
  (num(.context_window.used_percentage) // ""),
  (num(.context_window.current_usage.cache_read_input_tokens) // 0),
  (num(.context_window.current_usage.cache_creation_input_tokens) // 0),
  (num(.context_window.current_usage.input_tokens) // 0),
  (num(.context_window.current_usage.output_tokens) // 0),
  (.session_id // "default"),
  (num(.rate_limits.five_hour.used_percentage) // ""),
  (num(.rate_limits.five_hour.resets_at) // ""),
  (num(.rate_limits.seven_day.used_percentage) // ""),
  (num(.rate_limits.seven_day.resets_at) // ""),
  (.cwd // "")
')

{
  read -r model
  read -r context_size
  read -r used
  read -r cache_read
  read -r cache_creation
  read -r input_tokens
  read -r output_tokens
  read -r session_id
  read -r five_hour_pct
  read -r five_hour_reset
  read -r seven_day_pct
  read -r seven_day_reset
  read -r cwd
} <<< "$fields"

# Strip any parenthetical suffix, e.g. "Sonnet 5 (1M context)" -> "Sonnet 5".
model="${model%% (*}"

# Round to whole numbers up front so every later integer test is safe — the
# payload may carry floats (e.g. used_percentage: 7.5).
context_size=$(awk "BEGIN {printf \"%.0f\", $context_size}")

# Current context occupancy = the whole last-request window: cache read +
# cache creation + fresh input + output. This is the real "how full is the
# context" figure that used_percentage is computed from.
total_tokens=$(awk "BEGIN {printf \"%.0f\", $cache_read + $cache_creation + $input_tokens + $output_tokens}")

# Prefer the harness's own authoritative percentage; derive it only if absent.
if [ -n "$used" ]; then
  used=$(awk "BEGIN {printf \"%.0f\", $used}")
else
  used=$(awk "BEGIN {printf \"%.0f\", ($context_size > 0) ? $total_tokens * 100 / $context_size : 0}")
fi

# Sticky cache: current_usage is null before a session's first API call, and
# again right after /compact until the next API call repopulates it. That's
# the transient "0% | 0/1000k" flash. Rather than show a misleading 0, hold
# the last real reading for this session until the next turn produces a live
# number. Session ids are UUIDs, but sanitize anyway so nothing odd in the
# payload can steer the cache path somewhere unexpected.
session_id="${session_id//[^A-Za-z0-9._-]/_}"
cache_file="/tmp/claude-statusline-${session_id}.cache"

if [ "$total_tokens" -gt 0 ]; then
  # Live reading — trust it and refresh the cache ("tokens percent").
  echo "${total_tokens} ${used}" > "$cache_file" 2>/dev/null
elif [ -r "$cache_file" ]; then
  # Transient zero — reuse the last real reading instead of flashing 0.
  # Only accept plain non-negative integers: a truncated or clobbered cache
  # file must not leak junk like "garbage/200k" into the status line.
  read -r cached_tokens cached_used < "$cache_file"
  case "$cached_tokens" in ''|*[!0-9]*) ;; *) total_tokens=$cached_tokens ;; esac
  case "$cached_used"   in ''|*[!0-9]*) ;; *) used=$cached_used ;; esac
fi

[ "$used" -lt 0 ] 2>/dev/null && used=0
[ "$used" -gt 100 ] 2>/dev/null && used=100

# Progress bar (28 chars wide)
bar_width=28
filled=$(awk "BEGIN {printf \"%.0f\", $used * $bar_width / 100}")
[ "$filled" -lt 0 ] 2>/dev/null && filled=0
[ "$filled" -gt "$bar_width" ] 2>/dev/null && filled=$bar_width

bar=""
for ((i=0; i<filled; i++)); do bar="${bar}#"; done
for ((i=filled; i<bar_width; i++)); do bar="${bar}·"; done

status="${model} | [${bar}] ${used}%"

# Token count with a k suffix
if [ "$total_tokens" -ge 1000 ]; then
  tokens_display=$(awk "BEGIN {printf \"%.0f\", $total_tokens / 1000}")k
else
  tokens_display="${total_tokens}"
fi

if [ "$context_size" -ge 1000 ]; then
  context_display=$(awk "BEGIN {printf \"%.0f\", $context_size / 1000}")k
else
  context_display="${context_size}"
fi

status="${status} | ${tokens_display}/${context_display}"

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

# Shown in place of the countdown once a window has rolled over — "0m left"
# would read like a dead clock when it actually means a full window is ahead.
reset_label="let's start"

# A window shows up only if its percentage is present; the countdown is
# appended only if resets_at came with it. Subtraction goes through awk so a
# float epoch can't break bash's integer arithmetic.
add_limit_segment() {
  local label=$1 pct=$2 reset=$3
  [ -n "$pct" ] || return 0

  local countdown=""
  if [ -n "$reset" ]; then
    local remaining
    remaining=$(awk "BEGIN {printf \"%d\", $reset - $now_epoch}")
    if [ "$remaining" -le 0 ]; then
      # Past its reset time, the window has already rolled over — the payload
      # still carries the old window's number until the next API response
      # refreshes it. Report a fresh window rather than a stale "99%".
      pct=0
      countdown="$reset_label"
    else
      countdown="$(fmt_remaining "$remaining") left"
    fi
  fi

  pct=$(awk "BEGIN {p = $pct; if (p < 0) p = 0; if (p > 100) p = 100; printf \"%.0f\", p}")
  local seg="${label} - ${pct}%"
  [ -n "$countdown" ] && seg="${seg} (${countdown})"
  limit_segments+=("$seg")
}

add_limit_segment "5h" "$five_hour_pct" "$five_hour_reset"
add_limit_segment "7d" "$seven_day_pct" "$seven_day_reset"

for seg in "${limit_segments[@]}"; do
  status="${status} | ${seg}"
done

# Git branch / worktree info
if [ -z "$cwd" ]; then
  cwd="$(pwd)"
fi

if git -C "$cwd" rev-parse --is-inside-work-tree &>/dev/null; then
  branch=$(git -C "$cwd" branch --show-current 2>/dev/null)
  [ -z "$branch" ] && branch="detached"

  # Check if we're in a worktree (not the main working tree)
  main_tree=$(git -C "$cwd" worktree list --porcelain 2>/dev/null | head -1 | sed 's/^worktree //')
  current_tree=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null)

  if [ -n "$main_tree" ] && [ "$current_tree" != "$main_tree" ]; then
    wt_name=$(basename "$current_tree")
    status="${status} | wt:${wt_name} (${branch})"
  else
    status="${status} | ${branch}"
  fi
fi

echo "$status"
