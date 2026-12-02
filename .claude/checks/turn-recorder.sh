#!/usr/bin/env bash
# The turn recorder's test, with a known answer written before it runs.
#
# The recorder fires on every turn of every session, so its three failure modes
# each cost more than the thing it measures:
#
#   1. **Noise.** `UserPromptSubmit` stdout is injected into the model's
#      context. A single stray byte here is a tax on every turn forever.
#   2. **A hang.** An unbounded stdin read can hang a hook on its
#      first run, invisible to every hand run, and this one runs on every turn.
#   3. **A session id reaching the filesystem unsanitised**, since it is used
#      as a filename.
#
# Everything runs against a temporary directory. Nothing here touches memory/,
# .claude/telemetry/, or any other part of the repository.
#
# Usage: .claude/checks/turn-recorder.sh

set -u

HOOK="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/hooks/turn-recorder.sh"
FIXTURE="$(mktemp -d)"
TURNS="$FIXTURE/.claude/telemetry/turns"
trap 'rm -rf "$FIXTURE"' EXIT

failures=0
chk() { # chk <what> <want> <got>
  if [ "$2" = "$3" ]; then
    echo "  ok    $1"
  else
    echo "  FAIL  $1 — got [$3], want [$2]"
    failures=$((failures + 1))
  fi
}

fire() { printf '%s' "$1" | CLAUDE_PROJECT_DIR="$FIXTURE" bash "$HOOK"; }

out=$(fire '{"session_id":"abc-123","hook_event_name":"UserPromptSubmit","cwd":"/home/x"}')
chk "exits clean" "0" "$?"
chk "silent — UserPromptSubmit stdout reaches the model" "" "$out"

fire '{"session_id":"abc-123","hook_event_name":"Stop","cwd":"/x"}'
chk "a second event on the same session appends" "2" "$(wc -l < "$TURNS/abc-123.jsonl")"

line=$(head -1 "$TURNS/abc-123.jsonl")
chk "the line is JSON with the fields the reporting needs" \
  "cwd epoch event local session utc" \
  "$(printf '%s' "$line" | jq -r 'keys | join(" ")')"
chk "the event is named" "UserPromptSubmit" "$(printf '%s' "$line" | jq -r .event)"
chk "and nothing describes what the turn was about" "" \
  "$(printf '%s' "$line" | jq -r 'keys[] | select(test("summar|topic|goal|about|project"))')"

fire '{"session_id":"../../etc/passwd","hook_event_name":"Stop","cwd":"/x"}'
chk "a hostile session id cannot address a parent directory" "______etc_passwd.jsonl" \
  "$(ls "$TURNS" | grep passwd)"

fire '{"session_id":"a; rm -rf /","hook_event_name":"Stop","cwd":"/x"}'
chk "nor does shell punctuation survive" "1" "$(ls "$TURNS" | grep -c '^a__rm_-rf__\.jsonl$')"

fire 'not json at all'
chk "garbage on stdin exits clean" "0" "$?"
chk "and records as unknown rather than crashing" "1" "$(ls "$TURNS" | grep -c '^unknown\.jsonl$')"

# The hang. The writer is a process substitution, so the parent does not wait
# for it and what is timed is the hook alone. `timeout 20` is the backstop: a
# check that hangs is the same failure it exists to catch.
start=$(date +%s%N)
timeout 20 env CLAUDE_PROJECT_DIR="$FIXTURE" bash "$HOOK" \
  < <(printf '{"session_id":"held","hook_event_name":"Stop","cwd":"/x"}'; sleep 60)
rc=$?
elapsed=$(( ($(date +%s%N) - start) / 1000000 ))
chk "an unclosed stdin does not take the hook with it" "0" "$rc"
if [ "$elapsed" -lt 10000 ]; then
  echo "  ok    it is abandoned rather than waited on (${elapsed}ms)"
else
  echo "  FAIL  it waited ${elapsed}ms on a stdin nobody closed"
  failures=$((failures + 1))
fi
chk "and the turn is still recorded" "1" "$(ls "$TURNS" | grep -c '^held\.jsonl$')"

if [ "$failures" -eq 0 ]; then
  echo "the recorder holds."
  exit 0
fi
echo "$failures assertions failed."
exit 1
