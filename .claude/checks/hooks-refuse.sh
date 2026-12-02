#!/usr/bin/env bash
# Do the hooks actually refuse?
#
# Every guard in this OS is a mechanism that is supposed to say no, and a guard
# that has only ever been seen *not* firing, is the same evidence a hook that does
# nothing would produce. That is belief, not knowledge, and it is the standard
# this system rejects everywhere else.
#
# This runs the refusal path of all four guards:
#
#   frontmatter.sh          a record nobody could find again
#   lease.sh                two writers on one record
#   web-door.sh             an untrusted page inside a session that holds the user's records
#   records-committed.sh    a turn ending with a record only on this machine
#
# And one that refuses nothing, tested for the opposite property:
#
#   anti-drift.sh           states facts and never instructs, so what is checked
#                           is that it reports the user's words and never the
#                           harness's own records dressed as theirs
#
# **Nothing here touches memory/, archive/, or the real web-door log.** Every
# case builds its own scratch directory under /tmp and points the hook at that.
# A test that needed the real records to prove a guard would be a worse hazard
# than the guard is worth.
#
# Run it after changing any hook, and before believing one.
#
# Usage: .claude/checks/hooks-refuse.sh
# Exits 1 if any case fails.

set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fail=0

for t in test_frontmatter test_lease test_web_door test_records_committed test_anti_drift; do
  echo
  echo "── ${t#test_} ──"
  python3 "$here/hooks/$t.py" || fail=1
done

echo
if [ "$fail" -eq 0 ]; then
  echo "every guard refuses what it is supposed to refuse and nothing else, and anti-drift reports the user's words and nothing else"
else
  echo "a hook did not behave as designed — see the failures above"
fi
exit "$fail"
