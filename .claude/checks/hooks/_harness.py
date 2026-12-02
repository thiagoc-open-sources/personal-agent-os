"""Shared plumbing for the hook tests.

Nothing here knows where the repo is checked out — the root is derived, so the
suite survives the machine move it was written on.
"""
import json
import os
import subprocess

ROOT = os.environ.get("CLAUDE_PROJECT_DIR") or os.path.dirname(
    os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
)

GOOD_RECORD = "---\naliases: [a thing, another]\nupdated: 2026-08-28\n---\n\n# Fine\n"


def hook(name):
    return os.path.join(ROOT, ".claude", "hooks", name)


def check(name):
    return os.path.join(ROOT, ".claude", "checks", name)


def decision(result):
    """A PreToolUse result -> (verdict, reason).

    'silent' is a real verdict, not an absence: it means the hook said nothing
    and the ordinary permission flow runs.
    """
    if result.returncode != 0:
        return ("crashed", (result.stderr or "").strip()[:300])
    out = (result.stdout or "").strip()
    if not out:
        return ("silent", "")
    try:
        d = json.loads(out)["hookSpecificOutput"]
        return (d["permissionDecision"], d.get("permissionDecisionReason", ""))
    except Exception:
        return ("unparseable", out[:300])


def run(cmd, payload, cwd=None, env=None, timeout=90):
    return subprocess.run(
        cmd,
        input=payload if isinstance(payload, str) else json.dumps(payload),
        capture_output=True,
        text=True,
        cwd=cwd,
        env=env,
        timeout=timeout,
    )


class Suite:
    """Collects results so one failure does not hide the rest."""

    def __init__(self, subject):
        self.subject = subject
        self.results = []

    def expect(self, name, got, want, and_also=None):
        ok = got[0] == want
        if ok and and_also:
            ok = and_also(got[1])
        self.results.append((ok, name, got[0], want, got[1]))

    def assert_(self, name, ok, detail=""):
        self.results.append((bool(ok), name, str(ok), "True", detail))

    def report(self):
        npass = sum(1 for ok, *_ in self.results if ok)
        for ok, name, got, want, why in self.results:
            print(("  PASS  " if ok else "  FAIL  ") + name)
            if not ok:
                print("          wanted %s, got %s — %s" % (want, got, why[:200]))
        nfail = len(self.results) - npass
        print("\n%s: %d passed, %d failed" % (self.subject, npass, nfail))
        return nfail
