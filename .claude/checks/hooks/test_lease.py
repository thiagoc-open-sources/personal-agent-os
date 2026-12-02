#!/usr/bin/env python3
"""lease.sh — the write lease, on both paths.

The hook is fed crafted payloads against a scratch project root, so no lease
written here names a real record and no real record can be refused by it.

Two properties are being held at once, and they pull against each other: the
lease must refuse every non-holder, and it must fail open on everything it
cannot understand — because a lease hook that refuses everything costs the OS
its write path, which is worse than the overwrite it guards against.
"""
import json
import os
import shutil
import sys
import tempfile
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _harness import Suite, decision, hook, run  # noqa: E402

HOOK = hook("lease.sh")
LEASE = {
    "holder": "executor",
    "paths": ["memory/documents/a.md", "memory/projects/"],
    "what": "the alias sweep",
}
_dirs = []


def scratch(leases, age_min=0.0):
    root = tempfile.mkdtemp(prefix="leasehook-")
    _dirs.append(root)
    d = os.path.join(root, ".claude", "leases")
    os.makedirs(d)
    os.makedirs(os.path.join(root, "memory", "documents"))
    for name, body in leases.items():
        p = os.path.join(d, name)
        with open(p, "w") as f:
            f.write(body if isinstance(body, str) else json.dumps(body))
        if age_min:
            old = time.time() - age_min * 60
            os.utime(p, (old, old))
    return root


def ask(root, payload, ttl="60", cwd=None, raw=None):
    env = dict(os.environ, CLAUDE_PROJECT_DIR=root, LEASE_TTL_MIN=ttl)
    return decision(run([HOOK], raw if raw is not None else payload,
                        cwd=cwd if cwd is not None else root, env=env))


def main():
    s = Suite("lease.sh")
    root = scratch({"executor.json": LEASE})
    W = "Write"

    def write(path, **kw):
        return {"tool_name": kw.pop("tool", W), "tool_input": {"file_path": path}, **kw}

    # --- the case this hook was built for ---------------------------------
    s.expect("the main session writes a file it leased out -> DENY",
             ask(root, write(root + "/memory/documents/a.md")), "deny",
             lambda w: "the main session" in w and "alias sweep" in w)
    s.expect("Edit is gated, not only Write",
             ask(root, write(root + "/memory/documents/a.md", tool="Edit")), "deny")
    s.expect("a relative path is resolved against the repo",
             ask(root, write("memory/documents/a.md")), "deny")
    s.expect("...and from any other working directory too — the cwd is not trusted",
             ask(root, write("memory/documents/a.md"), cwd=os.path.expanduser("~")), "deny")
    s.expect("a different subagent -> DENY",
             ask(root, write(root + "/memory/documents/a.md", agent_type="retrieval")),
             "deny", lambda w: "retrieval" in w)
    s.expect("a directory lease covers a file beneath it",
             ask(root, write(root + "/memory/projects/x.md")), "deny",
             lambda w: "memory/projects/" in w)
    s.expect("a path that walks back into a leased file",
             ask(root, write(root + "/memory/../memory/documents/a.md")), "deny")
    s.expect("a second open lease still refuses",
             ask(scratch({"a-executor.json": LEASE,
                          "b-other.json": {"holder": "researcher",
                                           "paths": ["memory/documents/z.md"],
                                           "what": "a fetch"}}),
                 write("memory/documents/z.md")), "deny", lambda w: "researcher" in w)

    # --- the holder must get through, or the lease blocks its own work -----
    s.expect("the holder writing its own leased file",
             ask(root, write(root + "/memory/documents/a.md", agent_type="executor")),
             "silent")

    # --- everything outside the lease is untouched -------------------------
    s.expect("an unleased record", ask(root, write(root + "/memory/documents/b.md")), "silent")
    s.expect("a name that merely shares a prefix with a directory lease",
             ask(root, write(root + "/memory/projects-old.md")), "silent")
    s.expect("Read on a leased file", ask(root, write(root + "/memory/documents/a.md",
                                                      tool="Read")), "silent")
    s.expect("Bash is NOT gated — a known hole, asserted rather than assumed",
             ask(root, {"tool_name": "Bash",
                        "tool_input": {"command": "echo x > memory/documents/a.md"}}),
             "silent")
    s.expect("a file outside the repo is not ours to police",
             ask(root, write("/etc/passwd")), "silent")

    # --- fail open: a broken lease must never wedge the write path ---------
    s.expect("an expired lease (75 min against a 60 min TTL)",
             ask(scratch({"executor.json": LEASE}, age_min=75),
                 write("memory/documents/a.md")), "silent")
    s.expect("malformed lease JSON",
             ask(scratch({"executor.json": "{not json at all"}),
                 write("memory/documents/a.md")), "silent")
    s.expect("a lease naming no paths",
             ask(scratch({"executor.json": {"holder": "executor"}}),
                 write("memory/documents/a.md")), "silent")
    s.expect("a non-.json file in the lease directory is ignored",
             ask(scratch({"notes.txt": json.dumps(LEASE)}),
                 write("memory/documents/a.md")), "silent")
    nolease = tempfile.mkdtemp(prefix="noleases-")
    _dirs.append(nolease)
    s.expect("no lease directory at all", ask(nolease, write("memory/documents/a.md")),
             "silent")
    s.expect("garbage on stdin", ask(root, None, raw="}{not json"), "silent")
    s.expect("no file_path in tool_input",
             ask(root, {"tool_name": "Write", "tool_input": {}}), "silent")

    n = s.report()
    for d in _dirs:
        shutil.rmtree(d, ignore_errors=True)
    return n


if __name__ == "__main__":
    sys.exit(1 if main() else 0)
