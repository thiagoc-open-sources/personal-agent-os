#!/usr/bin/env bash
# The write lease — a PreToolUse hook on Write, Edit and NotebookEdit.
#
# Delegated writing used to be safe for one reason: the dispatcher waited. A
# subagent edited its files, returned, and only then did anyone else touch the
# tree. Running that same agent in the background removes the waiting and with
# it the safety — the orchestrator is now a concurrent writer, which the
# one-writer-per-file rule was never written against. Two writers on one record
# produce a blind overwrite, and it appears in nobody's report.
#
# A lease is the dispatcher naming, before it spawns anything, the files it is
# handing over. While that lease is open every other caller is refused those
# paths — the main session included, which is the case this exists for.
#
# The lease file is `.claude/leases/<name>.json`:
#
#   { "holder": "executor",
#     "paths":  ["memory/documents/a.md", "memory/projects/"],
#     "what":   "the alias sweep" }
#
# A path ending in `/` leases the directory and everything under it; anything
# else is one file. **There is no `opened` field: the file's mtime is the
# clock.** A timestamp written by hand is a timestamp that can be wrong, and
# "when was this taken" is exactly what an mtime already means.
#
# **Leases expire, and that is deliberate.** A run that dies leaves its lease
# behind, and a lease nothing can clear would wedge those records for good —
# which is a guard nobody would keep. LEASE_TTL_MIN bounds it. The hole that
# leaves is real and it is smaller than the one it replaces.
#
# **It fails open, unlike the web door.** A broken web door that refuses
# everything costs a fetch; a broken lease hook that refuses everything costs
# the OS its write path. So every error here falls through to silence, and the
# rule is written in `CLAUDE.md` as well, where it survives this file being
# absent or wrong.
#
# Contract: a decision on stdout, always exit 0.

set -uo pipefail

export LEASE_DIR="${CLAUDE_PROJECT_DIR:-.}/.claude/leases"
export LEASE_ROOT="${CLAUDE_PROJECT_DIR:-.}"
export LEASE_TTL_MIN=60

exec python3 -c '
import json, os, sys, time

GATED = {"Write", "Edit", "NotebookEdit", "MultiEdit"}

try:
    payload = json.load(sys.stdin)
except Exception:
    sys.exit(0)

if payload.get("tool_name", "") not in GATED:
    sys.exit(0)

target = (payload.get("tool_input") or {}).get("file_path")
if not isinstance(target, str) or not target:
    sys.exit(0)

root = os.path.abspath(os.environ.get("LEASE_ROOT", "."))
try:
    # A relative path is relative to the repo, never to wherever this hook
    # happened to be started. They are the same directory in practice, and
    # a guard that depends on that staying true is an assumption, not a guard:
    # from any other working directory a relative target resolved against the
    # cwd lands outside the repo and leaves the lease silently. Proved by test.
    absolute = target if os.path.isabs(target) else os.path.join(root, target)
    rel = os.path.relpath(os.path.abspath(absolute), root)
except Exception:
    sys.exit(0)
if rel.startswith(".."):
    sys.exit(0)          # outside the repo; not ours to police
rel = rel.replace(os.sep, "/")

# The caller. A subagent reports its type; the main session reports nothing,
# and nothing is never a holder — which is what makes the orchestrator the
# party this hook actually refuses.
caller = payload.get("agent_type") or None

ttl = float(os.environ.get("LEASE_TTL_MIN", "60")) * 60
lease_dir = os.environ.get("LEASE_DIR", "")

try:
    names = sorted(os.listdir(lease_dir))
except Exception:
    sys.exit(0)

def covers(paths, rel):
    for p in paths:
        if not isinstance(p, str) or not p:
            continue
        p = p.replace(os.sep, "/")
        if p.endswith("/"):
            if rel.startswith(p):
                return p
        elif rel == p:
            return p
    return None

for name in names:
    if not name.endswith(".json"):
        continue
    path = os.path.join(lease_dir, name)
    try:
        age = time.time() - os.path.getmtime(path)
        if age > ttl:
            continue                      # stale; a dead run may not wedge a record
        with open(path) as f:
            lease = json.load(f)
    except Exception:
        continue                          # an unreadable lease refuses nothing

    holder = lease.get("holder") or None
    hit = covers(lease.get("paths") or [], rel)
    if hit is None or holder == caller:
        continue

    who = caller or "the main session"
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": "deny",
        "permissionDecisionReason": (
            "%s is leased to %s (%s) for %s, and this call came from %s. "
            "Two writers on one record overwrite each other blindly and "
            "neither report says so. Wait for it to report, then make the "
            "change on what it left. Do not route around this — report the "
            "refusal in the reply."
            % (hit, holder or "another run", name[:-5],
               lease.get("what") or "delegated work", who)
        ),
    }}))
    sys.exit(0)

sys.exit(0)
'
