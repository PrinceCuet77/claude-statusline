#!/bin/bash
# Regenerate the copies of statusline-command.sh and statusline.conf.example
# that install.sh embeds in heredocs.
#
# install.sh has to be self-contained so `curl ... | bash` works, which means
# it carries duplicates of both files. Maintaining those by hand is how the
# repo and the installed copy silently drift apart. Generate them instead.
#
# Usage:
#   bash tools/sync-install.sh            # rewrite install.sh in place
#   bash tools/sync-install.sh --check    # exit 1 if it would change anything
set -euo pipefail

cd "$(dirname "$0")/.."

check_only=false
[ "${1-}" = "--check" ] && check_only=true

python3 - "$check_only" <<'PY'
import re, sys

check_only = sys.argv[1] == 'true'

script = open('statusline-command.sh').read().split('\n')
# The installed copy keeps its shebang but drops the repo-facing header comment,
# so start at the first real line of code.
start = next(i for i, l in enumerate(script) if l.startswith('input=$(cat)'))
script_body = '\n'.join(['#!/bin/bash'] + script[start:]).rstrip('\n')

conf_body = open('statusline.conf.example').read().rstrip('\n')

original = open('install.sh').read()
updated = original

for marker, body in (('STATUSLINE_EOF', script_body), ('CONF_EOF', conf_body)):
    pattern = r"(<< '%s'\n).*?(\n%s\n)" % (marker, marker)
    updated, n = re.subn(pattern, lambda m: m.group(1) + body + m.group(2),
                         updated, flags=re.S)
    if n != 1:
        sys.exit("error: expected exactly 1 %s heredoc in install.sh, found %d" % (marker, n))

if updated == original:
    print("install.sh is up to date")
elif check_only:
    sys.exit("error: install.sh is out of sync — run: bash tools/sync-install.sh")
else:
    open('install.sh', 'w').write(updated)
    print("install.sh regenerated from statusline-command.sh + statusline.conf.example")
PY
