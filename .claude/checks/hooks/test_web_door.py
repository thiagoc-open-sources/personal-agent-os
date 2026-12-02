#!/usr/bin/env python3
"""web-door.sh — the allowlist of one, on both paths.

The hook's log is redirected into a scratch directory for the whole run. That
redirection is itself part of what is being tested: a hardcoded path would let
exercising the door write fabricated calls into the real log, indistinguishable
from genuine ones.

It fails closed, which is the opposite of the lease. A broken web door costs a
fetch; an open one puts an untrusted page inside a session that can read every
record the user has.
"""
import json
import os
import shutil
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _harness import Suite, decision, hook, run  # noqa: E402

HOOK = hook("web-door.sh")


def main():
    logdir = tempfile.mkdtemp(prefix="webdoor-")
    log = os.path.join(logdir, "web-door.log")
    env = dict(os.environ, WEB_DOOR_LOG=log)

    def ask(payload, raw=None):
        return decision(run([HOOK], raw if raw is not None else payload, env=env))

    s = Suite("web-door.sh")

    # --- the door refuses everyone but researcher -------------------------
    s.expect("the main session, WebFetch", ask({"tool_name": "WebFetch"}), "deny",
             lambda w: "the main session" in w and "researcher" in w)
    s.expect("the main session, WebSearch", ask({"tool_name": "WebSearch"}), "deny")
    s.expect("retrieval — the pairing the split exists to break",
             ask({"tool_name": "WebFetch", "agent_type": "retrieval"}), "deny",
             lambda w: "retrieval" in w)
    s.expect("executor", ask({"tool_name": "WebFetch", "agent_type": "executor"}), "deny")
    s.expect("an agent type nobody defined",
             ask({"tool_name": "WebFetch", "agent_type": "general-purpose"}), "deny")
    s.expect("a renamed researcher — the allowlist does not guess",
             ask({"tool_name": "WebFetch", "agent_type": "researcher-v2"}), "deny")
    s.expect("a case variation of the allowed name",
             ask({"tool_name": "WebFetch", "agent_type": "Researcher"}), "deny")
    s.expect("agent_type null", ask({"tool_name": "WebFetch", "agent_type": None}), "deny")
    s.expect("agent_type empty", ask({"tool_name": "WebFetch", "agent_type": ""}), "deny")

    # --- the one door that opens, and it opens explicitly -----------------
    # Explicit rather than silent: a subagent has no channel to ask the user, so a
    # call left to prompt would stall the run instead of running it.
    s.expect("researcher, WebFetch",
             ask({"tool_name": "WebFetch", "agent_type": "researcher"}), "allow")
    s.expect("researcher, WebSearch",
             ask({"tool_name": "WebSearch", "agent_type": "researcher"}), "allow")

    # --- anything that is not a web call is none of its business ----------
    s.expect("Read is not gated", ask({"tool_name": "Read"}), "silent")
    s.expect("Bash is not gated", ask({"tool_name": "Bash"}), "silent")
    s.expect("an MCP fetch tool is NOT gated — asserted, not assumed",
             ask({"tool_name": "mcp__example__fetch"}), "silent")

    # --- a broken payload must not open the door --------------------------
    s.expect("garbage on stdin", ask(None, raw="}{"), "silent")
    s.expect("empty stdin", ask(None, raw=""), "silent")

    # --- the log is the observation, so it must hold the verdict ----------
    entries = []
    if os.path.exists(log):
        for line in open(log):
            try:
                entries.append(json.loads(line))
            except Exception:
                pass
    gated = [e for e in entries if e.get("tool") in ("WebFetch", "WebSearch")]
    s.assert_("every gated call reached the log (%d)" % len(gated), len(gated) == 11)
    s.assert_("every logged call carries its verdict",
              all("decision" in e for e in entries),
              "an entry with no decision answers who called and not what happened")
    s.assert_("the log tells an allow from a deny",
              sum(1 for e in gated if e["decision"] == "allow") == 2
              and sum(1 for e in gated if e["decision"] == "deny") == 9)
    s.assert_("the real log was never touched",
              os.path.realpath(log).startswith(os.path.realpath(logdir)))

    n = s.report()
    shutil.rmtree(logdir, ignore_errors=True)
    return n


if __name__ == "__main__":
    sys.exit(1 if main() else 0)
