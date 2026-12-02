#!/usr/bin/env bash
# Turn recorder — appends one line per hook event, and interprets nothing.
#
# The two numbers this exists to make real are assistant working time (the sum
# of UserPromptSubmit → Stop intervals) and elapsed span (first event to last).
# Both are computed later, from this log. Neither can be reconstructed after the
# fact, which is the whole reason the recorder ships before the reporting: a day
# not logged is a day gone, not a day that costs more later.
#
# It records WHAT happened and WHEN. It never records what the turn was about —
# attribution runs off the session's commits, which are already mechanical. A
# hook labelling its own turn would be a judgement wearing a measurement's
# clothes.
#
# One file per session, never one shared file. Two sessions appending to one
# log race on the append and conflict on the rebase; per-session files cannot.
#
# Contract: no stdout, ever, and always exit 0. Silence matters more here than
# in the other hooks — UserPromptSubmit stdout is injected into the model's
# context, so a chatty recorder would tax every single turn.
#
# stdin is read under a timeout. An unbounded read can hang a hook on its first run,
# invisible to every hand test, and this hook runs on every turn of every
# session.

set -u

payload=$(timeout 2 cat 2>/dev/null || true)

field() {
  printf '%s' "$payload" | jq -r --arg k "$1" '.[$k] // ""' 2>/dev/null || true
}

session=$(field session_id)
event=$(field hook_event_name)
cwd=$(field cwd)

[ -n "$session" ] || session="unknown"
[ -n "$event" ] || event="unknown"
[ -n "$cwd" ] || cwd="$PWD"

# A session id reaches the filesystem as a filename, so it is stripped to
# characters that cannot escape the directory or the shell.
safe=$(printf '%s' "$session" | tr -c 'A-Za-z0-9_-' '_' | cut -c1-64)
[ -n "$safe" ] || safe="unknown"

root="${CLAUDE_PROJECT_DIR:-$PWD}"
dir="$root/.claude/telemetry/turns"
mkdir -p "$dir" 2>/dev/null || exit 0

epoch=$(date -u '+%s' 2>/dev/null) || exit 0
utc=$(date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null) || exit 0
# Local time uses PERSONAL_OS_TZ when set, else the system timezone.
if [ -n "${PERSONAL_OS_TZ:-}" ]; then
  local_time=$(TZ="$PERSONAL_OS_TZ" date '+%Y-%m-%dT%H:%M:%S%z' 2>/dev/null) || local_time=""
else
  local_time=$(date '+%Y-%m-%dT%H:%M:%S%z' 2>/dev/null) || local_time=""
fi

jq -cn \
  --argjson epoch "$epoch" \
  --arg utc "$utc" \
  --arg local "$local_time" \
  --arg event "$event" \
  --arg session "$session" \
  --arg cwd "$cwd" \
  '{epoch:$epoch, utc:$utc, local:$local, event:$event, session:$session, cwd:$cwd}' \
  >> "$dir/$safe.jsonl" 2>/dev/null

exit 0
