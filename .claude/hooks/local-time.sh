#!/usr/bin/env bash
# Local time — a SessionStart hook for startup, resume and clear.
#
# The session opens with a bare date and no clock. The greeting is written
# before the first tool call, so without this the hour in it is invented.
#
# It states a fact. It never instructs. That is the same contract anti-drift.sh
# holds, and the reason both are safe: a statement cannot reach outside the
# current context because it does not reach anywhere.
#
# The zone comes from PERSONAL_OS_TZ (an IANA name such as Europe/London) when
# it is set, and from the system timezone otherwise.
#
# The hooks need bash, python3, jq, GNU date and timeout (on Windows: Git Bash
# or WSL).
#
# Contract: facts on stdout, always exit 0. A broken hook must never take the
# session with it.

if [ -n "${PERSONAL_OS_TZ:-}" ]; then
  export TZ="$PERSONAL_OS_TZ"
  date '+▸ Local time — %A %-d %B %Y, %H:%M ('"$PERSONAL_OS_TZ"').' 2>/dev/null
else
  date '+▸ Local time — %A %-d %B %Y, %H:%M (%Z).' 2>/dev/null
fi
exit 0
