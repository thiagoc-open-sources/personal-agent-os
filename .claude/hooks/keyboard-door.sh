#!/usr/bin/env bash
# The keyboard door — a SessionStart hook for startup, resume and clear.
#
# A session that read doors/text.md itself as its first act would spend one
# tool call, one round trip, before it could say hello. The OS is round-trip
# bound, so that call would be the whole boot cost. Instead the harness hands
# the door over at session start, and the session opens already knowing it.
#
# It states the door and never instructs beyond it; the door is the instruction
# and this is only the carrier. A missing door file prints nothing rather than
# failing: the local-time line is the guard that says settings loaded, and this
# hook adds no second one.
#
# Contract: the door on stdout, always exit 0.

root="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
door="$root/doors/text.md"

if [ -r "$door" ]; then
  printf '▸ The keyboard door, doors/text.md — already read, do not open it again:\n\n'
  cat "$door"
fi
exit 0
