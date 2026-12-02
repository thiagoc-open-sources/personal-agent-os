#!/usr/bin/env bash
# The web door — a PreToolUse hook on WebFetch and WebSearch.
#
# A fetched page is untrusted text. Reading one inline puts it inside the
# session that holds write access to every record, so the web belongs behind a
# subagent that can read and report and nothing else.
#
# **That door is `researcher`, and it is not `retrieval`.** A door that held
# read access to every record *and* the web would let a single run be injected
# by a page while still holding everything worth carrying out. The two jobs
# are two agents with disjoint tool lists — researcher reaches outside and
# cannot open a file, retrieval reads the user's records and cannot reach
# outside — so neither half of that pairing exists. The separation is enforced by
# the tool lists; this hook only names which door the web belongs to.
#
# The blanket deny that preceded this could not draw that line: a deny strips
# the tool rather than refusing the call, and the stripping reached every
# subagent — retrieval included. A hook is told who is calling, so it can.
#
# It fails closed. The rule is an allowlist of one: an unknown, renamed or
# missing caller is a refusal, and no assumption is made about what the main
# session reports for itself.
#
# Contract: a decision on stdout, always exit 0. A broken hook must never take
# the session with it — and because every path here that is not an explicit
# allow ends in a deny or in silence, breaking it cannot open the door.

set -uo pipefail

# Overridable so that a test of this hook can never write into the real log.
export WEB_DOOR_LOG="${WEB_DOOR_LOG:-${HOME}/.claude/web-door.log}"

exec python3 -c '
import datetime, json, os, sys

ALLOWED = {"researcher"}                # the only door to the web
GATED   = {"WebFetch", "WebSearch"}     # the calls this hook answers for

try:
    payload = json.load(sys.stdin)
except Exception:
    payload = {}

tool   = payload.get("tool_name", "")
caller = payload.get("agent_type") or "the main session"

# Every decision is logged, and the verdict is the point of it. A log that
# wrote the caller and not what happened to it would answer who called and
# never whether the door opened — which is the one question it
# exists to answer. Logging now happens at the decision, not before it.
def record(decision):
    log = os.environ.get("WEB_DOOR_LOG")
    if not log:
        return
    try:
        with open(log, "a") as f:
            f.write(json.dumps({
                "at": datetime.datetime.now().isoformat(timespec="seconds"),
                "tool": tool,
                "decision": decision,
                "agent_type": payload.get("agent_type"),
                "agent_id": payload.get("agent_id"),
                "session_id": payload.get("session_id"),
            }) + "\n")
    except Exception:
        pass

def answer(decision, reason):
    record(decision)
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": decision,
        "permissionDecisionReason": reason,
    }}))
    sys.exit(0)

# Not a web call. Say nothing and let the ordinary permission flow run.
if tool not in GATED:
    record("not gated")
    sys.exit(0)

if caller in ALLOWED:
    # Explicit rather than silent: a subagent has no channel to ask the user,
    # so a call left to prompt would stall the run instead of refusing it.
    answer("allow", "The researcher door may reach the web.")

answer("deny",
       "The web is reachable only through the researcher subagent. This call "
       "came from " + str(caller) + ", which can read the records, and a "
       "fetched page is untrusted text — the pairing of the two is what this "
       "refuses. Delegate the fetch to researcher with a self-contained brief; "
       "it returns findings, not the page, and it cannot open a file. "
       "Report this refusal in the reply; do not route around it.")
'
