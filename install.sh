#!/bin/bash
# Claude Code status line — one-shot installer.
# Works on macOS Terminal, Linux shells, Windows Git Bash, and WSL.
#
# Usage:
#   curl -o install.sh <raw-url-for-install.sh>
#   bash install.sh
set -euo pipefail

CLAUDE_DIR="$HOME/.claude"
SCRIPT_PATH="$CLAUDE_DIR/statusline-command.sh"
SETTINGS_PATH="$CLAUDE_DIR/settings.json"
CONF_PATH="$CLAUDE_DIR/statusline.conf"
CONF_DEFAULT_PATH="$CLAUDE_DIR/statusline.conf.default"

print_author_banner() {
  local lines=(
    "Author     : Rezoan Shakil Prince"
    "Profession : Senior Software Engineer, BJIT Ltd."
    "Portfolio  : https://princecuet77.github.io/"
    "GitHub     : https://github.com/PrinceCuet77"
    "LinkedIn   : https://www.linkedin.com/in/rezoan-shakil-prince/"
  )
  local max=0
  local line
  for line in "${lines[@]}"; do
    [ "${#line}" -gt "$max" ] && max=${#line}
  done
  local border="+"
  local i
  for ((i = 0; i < max + 2; i++)); do border="${border}-"; done
  border="${border}+"

  echo "$border"
  for line in "${lines[@]}"; do
    printf "| %-${max}s |\n" "$line"
  done
  echo "$border"
}

echo "Claude Code status line installer"
echo "=================================="

# --- 1. Check prerequisites -------------------------------------------------
missing=()
for cmd in bash awk git jq; do
  command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
done

if [ "${#missing[@]}" -gt 0 ]; then
  echo
  echo "Missing required tool(s): ${missing[*]}"
  case "$(uname -s)" in
    Darwin)
      echo "Install with:  brew install ${missing[*]}"
      ;;
    Linux)
      echo "Install with:  sudo apt-get install ${missing[*]}   (Debian/Ubuntu)"
      echo "           or: sudo dnf install ${missing[*]}       (Fedora)"
      echo "           or: sudo pacman -S ${missing[*]}         (Arch)"
      ;;
    MINGW*|MSYS*|CYGWIN*)
      echo "You're on Windows/Git Bash. bash, awk, and git ship with Git for Windows —"
      echo "if any of those are missing, reinstall it: https://git-scm.com/download/win"
      echo "For jq:  winget install jqlang.jq   (or: choco install jq / scoop install jq)"
      ;;
    *)
      echo "Install the missing tool(s) for your platform, then re-run this script."
      ;;
  esac
  exit 1
fi

mkdir -p "$CLAUDE_DIR"

# --- 2. Write the status line script ----------------------------------------
cat > "$SCRIPT_PATH" << 'STATUSLINE_EOF'
#!/bin/bash
input=$(cat)

# Empty, malformed, or non-object input: print nothing rather than a half-built
# status line full of shell errors. Claude Code renders no status line for this
# frame and picks up again on the next one. This guard runs BEFORE the config is
# sourced, so a broken config can never turn "print nothing" into "print errors".
[ -n "$input" ] || exit 0
echo "$input" | jq -e 'type == "object"' >/dev/null 2>&1 || exit 0

# ---------------------------------------------------------------- settings --
# Defaults live in _DEF_* and are copied into the live names before the config
# is sourced. Seeding unconditionally matters: these are ALL-CAPS names, so
# without it an exported SEPARATOR (or similar) from the user's shell would
# leak in as a setting.
_DEF_COLOR_MODE=auto
_DEF_COLOR_OK="32"
_DEF_COLOR_WARN="33"
_DEF_COLOR_CRIT="1;31"
_DEF_CTX_WARN=70
_DEF_CTX_CRIT=90
_DEF_LIMIT_WARN=60
_DEF_LIMIT_CRIT=85
_DEF_RESERVE_COLUMNS=12
_DEF_ASSUME_COLUMNS=
_DEF_GIT_MAX_WIDTH=24
_DEF_LAYOUT=auto
_DEF_BAR_WIDTH=28
_DEF_BAR_FILL="#"
_DEF_BAR_EMPTY="·"
_DEF_SEPARATOR=" | "
_DEF_RESET_LABEL="let's start"
_DEF_LABEL_FIVE_HOUR="5h"
_DEF_LABEL_SEVEN_DAY="7d"
_DEF_SHOW_MODEL=true
_DEF_SHOW_BAR=true
_DEF_SHOW_TOKENS=true
_DEF_SHOW_LIMITS=true
_DEF_SHOW_GIT=true

_CONF_KEYS="COLOR_MODE COLOR_OK COLOR_WARN COLOR_CRIT CTX_WARN CTX_CRIT
LIMIT_WARN LIMIT_CRIT RESERVE_COLUMNS ASSUME_COLUMNS GIT_MAX_WIDTH LAYOUT
BAR_WIDTH BAR_FILL BAR_EMPTY SEPARATOR RESET_LABEL LABEL_FIVE_HOUR
LABEL_SEVEN_DAY SHOW_MODEL SHOW_BAR SHOW_TOKENS SHOW_LIMITS SHOW_GIT"

for _k in $_CONF_KEYS; do eval "$_k=\$_DEF_$_k"; done

conf="${CLAUDE_STATUSLINE_CONF:-$HOME/.claude/statusline.conf}"
if [ -f "$conf" ] && [ -r "$conf" ]; then
  # The redirect is scoped to the sourcing itself, so a stray `echo` in the
  # config can't corrupt the status line and a syntax error can't reach stderr.
  # shellcheck source=/dev/null
  . "$conf" >/dev/null 2>&1 || true
fi
# Required, not defensive: install.sh opens with `set -euo pipefail`, and a user
# who copies that idiom into their config would otherwise abort this script at
# the first `[ ... ] && ...` whose test is false. Also restore IFS for `read`.
set +e +u +o pipefail
IFS=$' \t\n'

# Normalize every value before the type checks below. Stripping CR rescues a
# config saved with Windows line endings (otherwise `SHOW_TOKENS=false<CR>`
# wouldn't match "false" and would silently fall back); ESC and newline would
# break the width math and the one-line contract.
for _k in $_CONF_KEYS; do
  eval "_v=\$$_k"
  _v=${_v//$'\r'/}; _v=${_v//$'\n'/}; _v=${_v//$'\033'/}
  eval "$_k=\$_v"
done

# Validate against a literal key list — never one derived from the config.
for _k in CTX_WARN CTX_CRIT LIMIT_WARN LIMIT_CRIT RESERVE_COLUMNS GIT_MAX_WIDTH BAR_WIDTH; do
  eval "_v=\$$_k"
  case "$_v" in
    ''|*[!0-9]*) eval "$_k=\$_DEF_$_k" ;;
    *) [ "$_v" -gt 200 ] 2>/dev/null && eval "$_k=\$_DEF_$_k" ;;
  esac
done
case "$ASSUME_COLUMNS" in *[!0-9]*) ASSUME_COLUMNS= ;; esac
for _k in COLOR_OK COLOR_WARN COLOR_CRIT; do
  eval "_v=\$$_k"
  case "$_v" in ''|*[!0-9\;]*) eval "$_k=\$_DEF_$_k" ;; esac
done
[ -n "$BAR_FILL" ]  || BAR_FILL=$_DEF_BAR_FILL
[ -n "$BAR_EMPTY" ] || BAR_EMPTY=$_DEF_BAR_EMPTY
case "$COLOR_MODE" in auto|always|never) ;; *) COLOR_MODE=$_DEF_COLOR_MODE ;; esac
case "$LAYOUT" in auto|full|compact|minimal) ;; *) LAYOUT=$_DEF_LAYOUT ;; esac
for _k in SHOW_MODEL SHOW_BAR SHOW_TOKENS SHOW_LIMITS SHOW_GIT; do
  eval "_v=\$$_k"
  case "$_v" in true|false) ;; *) eval "$_k=\$_DEF_$_k" ;; esac
done

# ------------------------------------------------------------------ colors --
# No `[ -t 1 ]` test: Claude Code captures stdout through a pipe, so it is
# always false and would silently disable color everywhere. $'\033[' is a bash
# builtin expansion — no tput, no fork.
color_enabled=1
case "$COLOR_MODE" in
  never)  color_enabled=0 ;;
  always) color_enabled=1 ;;
  *)      [ -n "${NO_COLOR+x}" ] && color_enabled=0
          [ "${TERM-}" = "dumb" ] && color_enabled=0
          if [ -n "${CLICOLOR_FORCE-}" ] && [ "${CLICOLOR_FORCE}" != "0" ]; then
            color_enabled=1
          fi ;;
esac

if [ "$color_enabled" = 1 ]; then
  c_ok=$'\033['"${COLOR_OK}"m
  c_warn=$'\033['"${COLOR_WARN}"m
  c_crit=$'\033['"${COLOR_CRIT}"m
  c_reset=$'\033[0m'
else
  c_ok=""; c_warn=""; c_crit=""; c_reset=""
fi

# $1=pct $2=warn $3=crit -> sets $pc
pick_color() {
  if   [ "$1" -ge "$3" ] 2>/dev/null; then pc=$c_crit
  elif [ "$1" -ge "$2" ] 2>/dev/null; then pc=$c_warn
  else pc=$c_ok
  fi
}

# ------------------------------------------------------------------ budget --
# Unknown width means "don't shrink" — guessing 80 would regress every user on
# Claude Code < 2.1.153 from a working full line to a truncated one.
budget=99999
_cols=
if [ -n "$ASSUME_COLUMNS" ]; then _cols=$ASSUME_COLUMNS
elif [ -n "${COLUMNS-}" ]; then _cols=$COLUMNS
fi
case "$_cols" in ''|0|*[!0-9]*) _cols= ;; esac
if [ -n "$_cols" ]; then
  budget=$(( _cols - RESERVE_COLUMNS ))
  [ "$budget" -lt 8 ] && budget=8
fi

# -------------------------------------------------------------- parse input --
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

# ------------------------------------------------------------ plain segments --
# Everything below is PLAIN TEXT or integers. Colour is applied only in
# render_line. ${#} is never applied to the bar (its width is known by
# construction) because ${#} counts bytes under LC_ALL=C — the "·" empty glyph
# measures 1 under UTF-8 and 2 under C, so measuring it would be wrong half
# the time.
build_bar() {                       # $1 = width -> sets $bar
  local w=$1 f i
  f=$(( (used * w + 50) / 100 ))
  [ "$f" -lt 0 ] && f=0
  [ "$f" -gt "$w" ] && f=$w
  bar=""
  for ((i=0; i<f;  i++)); do bar="${bar}${BAR_FILL}"; done
  for ((i=f; i<w; i++)); do bar="${bar}${BAR_EMPTY}"; done
}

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
seg_tokens="${tokens_display}/${context_display}"

# Claude.ai usage-limit windows (Pro/Max subscribers only; absent on other
# plans, and before the session's first API response). Claude Code exposes
# two rolling windows, not a calendar "daily" one: "5h" is the short session
# limit, "7d" is the weekly limit. Each carries a used_percentage and a
# resets_at (Unix epoch seconds) that we turn into a "time left" countdown.
fmt_remaining() {                   # $1 = secs -> sets $rem_long, $rem_short
  local secs=$1 days hours mins
  [ "$secs" -lt 0 ] 2>/dev/null && secs=0
  days=$(( secs / 86400 ))
  hours=$(( (secs % 86400) / 3600 ))
  mins=$(( (secs % 3600) / 60 ))
  if [ "$days" -gt 0 ]; then
    rem_long="${days}d ${hours}h"; rem_short="${days}d${hours}h"
  elif [ "$hours" -gt 0 ]; then
    rem_long="${hours}h ${mins}m"; rem_short="${hours}h${mins}m"
  else
    rem_long="${mins}m"; rem_short="${mins}m"
  fi
}

now_epoch=$(date +%s)
lim_label=(); lim_pct=(); lim_long=(); lim_short=()

# For STATUSLINE_DEBUG only: a window's start is `resets_at` minus its length,
# and that timestamp is what you match against a transcript to find the request
# that opened it. Recorded here (never printed to the status line) because the
# raw epochs are consumed and reshaped below.
dbg_window=""
note_window() {                     # $1 = label  $2 = resets_at  $3 = length secs
  [ -n "${STATUSLINE_DEBUG-}" ] || return 0
  [ -n "$2" ] || { dbg_window="${dbg_window}${1}=absent "; return 0; }
  local r s
  r=$(awk "BEGIN {printf \"%d\", $2}")
  s=$(( r - $3 ))
  dbg_window="${dbg_window}${1}=[start $(date -d "@$s" '+%F %T' 2>/dev/null || echo "$s")"
  dbg_window="${dbg_window} reset $(date -d "@$r" '+%F %T' 2>/dev/null || echo "$r")] "
}
note_window 5h "$five_hour_reset" 18000
note_window 7d "$seven_day_reset" 604800

# A window shows up only if its percentage is present; the countdown is
# appended only if resets_at came with it. Subtraction goes through awk so a
# float epoch can't break bash's integer arithmetic.
add_limit_segment() {
  local label=$1 pct=$2 reset=$3 remaining
  [ -n "$pct" ] || return 0

  rem_long=""; rem_short=""
  if [ -n "$reset" ]; then
    remaining=$(awk "BEGIN {printf \"%d\", $reset - $now_epoch}")
    if [ "$remaining" -le 0 ]; then
      # Past its reset time, the window has already rolled over — the payload
      # still carries the old window's number until the next API response
      # refreshes it. Report a fresh window rather than a stale "99%".
      pct=0
      rem_long="$RESET_LABEL"; rem_short="$RESET_LABEL"
    else
      fmt_remaining "$remaining"
      rem_long="$rem_long left"
    fi
  fi

  pct=$(awk "BEGIN {p = $pct; if (p < 0) p = 0; if (p > 100) p = 100; printf \"%.0f\", p}")
  lim_label+=("$label"); lim_pct+=("$pct")
  lim_long+=("$rem_long"); lim_short+=("$rem_short")
}

if [ "$SHOW_LIMITS" = true ]; then
  add_limit_segment "$LABEL_FIVE_HOUR" "$five_hour_pct" "$five_hour_reset"
  add_limit_segment "$LABEL_SEVEN_DAY" "$seven_day_pct" "$seven_day_reset"
fi

# Git branch / worktree info
if [ -z "$cwd" ]; then
  cwd="$(pwd)"
fi

seg_git=""; git_branch_only=""
if [ "$SHOW_GIT" = true ] && git -C "$cwd" rev-parse --is-inside-work-tree &>/dev/null; then
  branch=$(git -C "$cwd" branch --show-current 2>/dev/null)
  [ -z "$branch" ] && branch="detached"
  git_branch_only="$branch"

  # Check if we're in a worktree (not the main working tree)
  main_tree=$(git -C "$cwd" worktree list --porcelain 2>/dev/null | head -1 | sed 's/^worktree //')
  current_tree=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null)

  if [ -n "$main_tree" ] && [ "$current_tree" != "$main_tree" ]; then
    seg_git="wt:$(basename "$current_tree") (${branch})"
  else
    seg_git="$branch"
  fi
fi

# Cap the git segment before the ladder runs, so a 45-char branch can't push
# the model off a wide terminal. Worktree decoration is shed first.
if [ -n "$seg_git" ] && [ "${#seg_git}" -gt "$GIT_MAX_WIDTH" ]; then
  seg_git="$git_branch_only"
  if [ "${#seg_git}" -gt "$GIT_MAX_WIDTH" ]; then
    seg_git="${seg_git:0:$((GIT_MAX_WIDTH-1))}…"
  fi
fi

# ------------------------------------------------------------------ layout --
# Ladder: sacrifice redundant information before unique, decoration before
# numbers. The bar restates the % it sits next to; tokens/window restates it
# against a constant; countdowns change slowly. The branch, the context % and
# the limit %s are each the only place their fact appears.
#
#  L0 full            L3 bar 8            L6 no countdowns     L9 no 5h
#  L1 bar 16          L4 no bar           L7 no model
#  L2 short countdown L5 no tokens        L8 no 7d
compose_level() {                   # $1 = level -> fills parts/part_color/part_w
  local lvl=$1 bar_w=0 cd=long want_tokens=1 want_model=1 nlim=2 i pct cd_text seg pc

  case "$lvl" in
    0) bar_w=$BAR_WIDTH ;;
    1) bar_w=16 ;;
    2) bar_w=16; cd=short ;;
    3) bar_w=8;  cd=short ;;
    4) bar_w=0;  cd=short ;;
    5) bar_w=0;  cd=short; want_tokens=0 ;;
    6) bar_w=0;  cd=none;  want_tokens=0 ;;
    7) bar_w=0;  cd=none;  want_tokens=0; want_model=0 ;;
    8) bar_w=0;  cd=none;  want_tokens=0; want_model=0; nlim=1 ;;
    *) bar_w=0;  cd=none;  want_tokens=0; want_model=0; nlim=0 ;;
  esac
  [ "$SHOW_BAR" = true ] || bar_w=0
  [ "$SHOW_TOKENS" = true ] || want_tokens=0
  [ "$SHOW_MODEL" = true ] || want_model=0
  [ "$bar_w" -gt "$BAR_WIDTH" ] && bar_w=$BAR_WIDTH

  parts=(); part_color=(); part_w=()

  if [ "$want_model" = 1 ] && [ -n "$model" ]; then
    parts+=("$model"); part_color+=(""); part_w+=("${#model}")
  fi

  pick_color "$used" "$CTX_WARN" "$CTX_CRIT"
  if [ "$bar_w" -gt 0 ]; then
    build_bar "$bar_w"
    # Width by construction: "[" + bar + "] " + used + "%"
    parts+=("[${bar}] ${used}%"); part_color+=("$pc")
    part_w+=($(( bar_w + 4 + ${#used} )))
  else
    parts+=("${used}%"); part_color+=("$pc"); part_w+=($(( ${#used} + 1 )))
  fi

  if [ "$want_tokens" = 1 ]; then
    parts+=("$seg_tokens"); part_color+=(""); part_w+=("${#seg_tokens}")
  fi

  for ((i=0; i<${#lim_label[@]} && i<nlim; i++)); do
    pct=${lim_pct[i]}
    seg="${lim_label[i]} - ${pct}%"
    if [ "$cd" != none ]; then
      if [ "$cd" = long ]; then cd_text=${lim_long[i]}; else cd_text=${lim_short[i]}; fi
      [ -n "$cd_text" ] && seg="${seg} (${cd_text})"
    fi
    pick_color "$pct" "$LIMIT_WARN" "$LIMIT_CRIT"
    parts+=("$seg"); part_color+=("$pc"); part_w+=("${#seg}")
  done

  if [ -n "$seg_git" ]; then
    parts+=("$seg_git"); part_color+=(""); part_w+=("${#seg_git}")
  fi

  line_w=0
  for ((i=0; i<${#parts[@]}; i++)); do
    (( i > 0 )) && line_w=$(( line_w + ${#SEPARATOR} ))
    line_w=$(( line_w + part_w[i] ))
  done
}

# Assemble, clipping on plain widths and applying colour in the same pass so
# the two never disagree.
render_line() {
  local i n=${#parts[@]} left=$budget sepw=${#SEPARATOR} p w
  line=""
  for ((i=0; i<n; i++)); do
    if (( i > 0 )); then
      (( left < sepw + 1 )) && break
      line="${line}${SEPARATOR}"; left=$(( left - sepw ))
    fi
    p=${parts[i]}; w=${part_w[i]}
    if (( w > left )); then
      # Clip the PLAIN string; the bar is the only part whose width isn't its
      # character count, and by this point it has already been dropped or fits.
      p=${p:0:left}; w=$left
    fi
    if [ -n "${part_color[i]}" ]; then
      line="${line}${part_color[i]}${p}${c_reset}"
    else
      line="${line}${p}"
    fi
    left=$(( left - w ))
    (( left <= 0 )) && break
  done
}

case "$LAYOUT" in
  full)    compose_level 0 ;;
  compact) compose_level 4 ;;
  minimal) compose_level 7 ;;
  *)       for level in 0 1 2 3 4 5 6 7 8 9; do
             compose_level "$level"
             [ "$line_w" -le "$budget" ] && break
           done ;;
esac
render_line

if [ -n "${STATUSLINE_DEBUG-}" ]; then
  printf 'statusline: level=%s budget=%s line_w=%s parts=%s widths=%s\n' \
    "${level-pinned}" "$budget" "$line_w" "${#parts[@]}" "${part_w[*]}" >&2
  printf 'statusline: windows: %s\n' "${dbg_window:-none}" >&2
fi

printf '%s\n' "$line"
STATUSLINE_EOF

chmod +x "$SCRIPT_PATH"
echo "Wrote $SCRIPT_PATH"

# --- 3. Settings file (create once; never overwrite the user's copy) --------
# The reference copy is installer-owned and always refreshed, so there's
# something to diff against after an update.
cat > "$CONF_DEFAULT_PATH" << 'CONF_EOF'
# ~/.claude/statusline.conf — settings for the Claude Code status line.
#
# THIS FILE IS SOURCED BY BASH. Treat it exactly like ~/.bashrc: put only
# assignments here, and never paste in anything you don't trust. A bare
# `exit` in this file will blank your status line.
#
# Unknown keys are ignored. A bad value falls back to its default silently,
# so a typo costs you a color, never the whole line.
#
# install.sh creates this file ONLY IF IT IS MISSING — your edits survive
# re-running the installer. The current defaults are always rewritten to
# ~/.claude/statusline.conf.default; diff against that after an update to
# see what's new. Read fresh on every render; nothing to reload.

# ------------------------------------------------------------------ color --
# auto   = color on, unless NO_COLOR is set or TERM=dumb   (recommended)
# always = always emit color        never = plain text only
COLOR_MODE=auto

# SGR parameters only: digits and ';'. 30-37 fg, 90-97 bright, 1 bold, 2 dim.
# Raw escape sequences are rejected — these are parameters, not escapes.
COLOR_OK="32"          # green
COLOR_WARN="33"        # yellow
COLOR_CRIT="1;31"      # bold red

# Percentage at which each meter turns yellow, then red.
CTX_WARN=70            # context bar and %
CTX_CRIT=90

LIMIT_WARN=60          # 5h / 7d meters — deliberately earlier than context,
LIMIT_CRIT=85          # because you can't /compact your way out of a rate limit.

# ------------------------------------------------------------------ width --
# Claude Code >= 2.1.153 exports COLUMNS, and the line shortens itself to fit.
# On older versions COLUMNS is unset and the line renders at full length,
# exactly as it always has.

# Columns held back on the right so Claude Code's own notifications
# ("Context low", "accept edits on", ...) don't collide with the line.
RESERVE_COLUMNS=12

# Pin a width instead of trusting COLUMNS. Empty = use COLUMNS.
ASSUME_COLUMNS=

# Longest the git segment gets before it is shortened with a "…".
GIT_MAX_WIDTH=24

# auto    = shrink to fit the terminal   (recommended)
# full    = never shrink, even if it wraps
# compact = pin a mid-size layout        minimal = pin the smallest layout
LAYOUT=auto

# ---------------------------------------------------------------- content --
BAR_WIDTH=28              # widest the bar ever gets; it shrinks on narrow terminals
BAR_FILL="#"              # must be exactly one column wide
BAR_EMPTY="·"

# ASCII recommended for these. Wide/CJK/emoji glyphs measure as one column
# here but render as two, which can make the line wrap.
SEPARATOR=" | "
RESET_LABEL="let's start"  # shown once a rate-limit window has rolled over
LABEL_FIVE_HOUR="5h"
LABEL_SEVEN_DAY="7d"

# Turn whole segments off.
SHOW_MODEL=true
SHOW_BAR=true
SHOW_TOKENS=true
SHOW_LIMITS=true
SHOW_GIT=true
CONF_EOF
echo "Wrote $CONF_DEFAULT_PATH (reference copy of every option)"

if [ -f "$CONF_PATH" ]; then
  echo "Kept your existing $CONF_PATH"
  echo "  See what's new in this release with:"
  echo "    diff $CONF_PATH $CONF_DEFAULT_PATH"
else
  cp "$CONF_DEFAULT_PATH" "$CONF_PATH"
  echo "Created $CONF_PATH"
fi

# --- 4. Wire it up in settings.json (merge, don't clobber) -----------------
STATUSLINE_KEY='{"type":"command","command":"~/.claude/statusline-command.sh"}'

if [ -f "$SETTINGS_PATH" ]; then
  if ! jq -e . "$SETTINGS_PATH" >/dev/null 2>&1; then
    echo
    echo "$SETTINGS_PATH exists but isn't valid JSON — leaving it untouched."
    echo "Add this key to it manually:"
    echo "  \"statusLine\": $STATUSLINE_KEY"
    exit 1
  fi
  backup="$SETTINGS_PATH.bak.$(date +%Y%m%d%H%M%S)"
  cp "$SETTINGS_PATH" "$backup"
  tmp=$(mktemp)
  jq --argjson sl "$STATUSLINE_KEY" '.statusLine = $sl' "$SETTINGS_PATH" > "$tmp" && mv "$tmp" "$SETTINGS_PATH"
  echo "Updated $SETTINGS_PATH (your previous version was backed up to $backup)"
else
  jq -n --argjson sl "$STATUSLINE_KEY" '{statusLine: $sl}' > "$SETTINGS_PATH"
  echo "Created $SETTINGS_PATH"
fi

echo
echo "Done. Open (or reload) Claude Code in any project — the status line shows on the next render."
echo
print_author_banner
