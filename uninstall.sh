#!/bin/bash
# Claude Code status line — uninstaller.
# Reverses install.sh: removes the installed script, removes the statusLine
# key from ~/.claude/settings.json (only if it's still pointing at this
# script), and clears the sticky-cache files under /tmp.
#
# Your ~/.claude/statusline.conf is left alone unless you pass --purge.
#
# Usage:
#   bash uninstall.sh
#   bash uninstall.sh --purge     # also delete your settings file
set -euo pipefail

CLAUDE_DIR="$HOME/.claude"
SCRIPT_PATH="$CLAUDE_DIR/statusline-command.sh"
SETTINGS_PATH="$CLAUDE_DIR/settings.json"
CONF_PATH="$CLAUDE_DIR/statusline.conf"
CONF_DEFAULT_PATH="$CLAUDE_DIR/statusline.conf.default"
STATUSLINE_COMMAND='~/.claude/statusline-command.sh'

# A flag, not a prompt: the README documents piping the installer through bash,
# so stdin isn't reliably a terminal here.
purge=false
for arg in "$@"; do
  case "$arg" in
    --purge) purge=true ;;
    -h|--help)
      echo "Usage: bash uninstall.sh [--purge]"
      echo "  --purge   also delete $CONF_PATH (your settings)"
      exit 0 ;;
    *)
      echo "Unknown option: $arg" >&2
      echo "Usage: bash uninstall.sh [--purge]" >&2
      exit 1 ;;
  esac
done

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

echo "Claude Code status line uninstaller"
echo "===================================="
echo

did_something=false

# --- 1. Remove the statusLine key from settings.json, only if it's ours ----
if [ -f "$SETTINGS_PATH" ]; then
  if jq -e . "$SETTINGS_PATH" >/dev/null 2>&1; then
    current_command=$(jq -r '.statusLine.command // empty' "$SETTINGS_PATH")
    if [ "$current_command" = "$STATUSLINE_COMMAND" ]; then
      backup="$SETTINGS_PATH.bak.$(date +%Y%m%d%H%M%S)"
      cp "$SETTINGS_PATH" "$backup"
      tmp=$(mktemp)
      jq 'del(.statusLine)' "$SETTINGS_PATH" > "$tmp" && mv "$tmp" "$SETTINGS_PATH"
      echo "Removed statusLine from $SETTINGS_PATH (your previous version was backed up to $backup)"
      did_something=true
    else
      echo "$SETTINGS_PATH's statusLine doesn't point at $STATUSLINE_COMMAND — leaving settings.json untouched."
      echo "(Looks like you've since pointed it elsewhere, or removed it already.)"
    fi
  else
    echo "$SETTINGS_PATH exists but isn't valid JSON — leaving it untouched."
    echo "If it has a \"statusLine\" key referencing \"$STATUSLINE_COMMAND\", remove that key by hand."
  fi
else
  echo "No $SETTINGS_PATH found — nothing to update there."
fi

# --- 2. Remove the installed script -----------------------------------------
if [ -f "$SCRIPT_PATH" ]; then
  rm -f "$SCRIPT_PATH"
  echo "Removed $SCRIPT_PATH"
  did_something=true
else
  echo "No $SCRIPT_PATH found — nothing to remove."
fi

# --- 3. Settings file -------------------------------------------------------
# The .default copy is installer-owned and always goes. The real config is the
# user's work, so it survives unless they explicitly ask for it to go.
if [ -f "$CONF_DEFAULT_PATH" ]; then
  rm -f "$CONF_DEFAULT_PATH"
  echo "Removed $CONF_DEFAULT_PATH"
  did_something=true
fi

if [ -f "$CONF_PATH" ]; then
  if [ "$purge" = true ]; then
    rm -f "$CONF_PATH"
    echo "Removed $CONF_PATH"
    did_something=true
  else
    echo "Left $CONF_PATH in place (that's yours)."
    echo "  Remove it too with:  bash uninstall.sh --purge"
  fi
fi

# --- 4. Clear sticky-cache files --------------------------------------------
cache_removed=0
for f in /tmp/claude-statusline-*.cache; do
  [ -e "$f" ] || continue
  rm -f "$f"
  cache_removed=$((cache_removed + 1))
done
if [ "$cache_removed" -gt 0 ]; then
  echo "Removed $cache_removed sticky-cache file(s) from /tmp"
  did_something=true
fi

echo
if [ "$did_something" = true ]; then
  echo "Done. Claude Code falls back to its default status line on the next render."
else
  echo "Nothing to uninstall — this status line wasn't installed here (or was already removed)."
fi

echo
print_author_banner
