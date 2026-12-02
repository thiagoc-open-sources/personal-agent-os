#!/usr/bin/env python3
"""frontmatter.sh — the check that makes a record findable, on its refusal path.

Every case builds its own scratch tree under /tmp and points the check at it.
The real memory/ is never the argument, so a failure here can only ever be a
fabricated record.
"""
import os
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _harness import GOOD_RECORD, Suite, check  # noqa: E402

CHECK = check("frontmatter.sh")

# (name, path under the scratch tree, body, must the check refuse, what it must say)
CASES = [
    ("a good record passes", "documents/ok.md", GOOD_RECORD, False, None),
    ("no frontmatter at all", "documents/bad.md",
     "# Just a heading\n\nnothing above it\n", True, "no frontmatter"),
    ("frontmatter not on line 1", "documents/bad.md",
     "\n---\naliases: [x]\nupdated: 2026-08-28\n---\n", True, "no frontmatter"),
    ("missing aliases:", "documents/bad.md",
     "---\nupdated: 2026-08-28\n---\n", True, "missing 'aliases:'"),
    ("missing updated:", "documents/bad.md",
     "---\naliases: [x]\n---\n", True, "missing 'updated:'"),
    # The three below are the reason the check reads values and not just keys:
    # each one satisfies a presence test and leaves the record as unfindable as
    # no frontmatter at all.
    ("empty inline aliases []", "documents/bad.md",
     "---\naliases: []\nupdated: 2026-08-28\n---\n", True, "empty 'aliases:'"),
    ("aliases: with nothing after it", "documents/bad.md",
     "---\naliases:\nupdated: 2026-08-28\n---\n", True, "empty 'aliases:'"),
    ("aliases: [ , , ] — punctuation only", "documents/bad.md",
     "---\naliases: [ , , ]\nupdated: 2026-08-28\n---\n", True, "empty 'aliases:'"),
    ("updated: with no value", "documents/bad.md",
     "---\naliases: [x]\nupdated:\n---\n", True, "empty 'updated:'"),
    ("block-style aliases pass", "documents/ok.md",
     "---\naliases:\n  - a thing\n  - another\nupdated: 2026-08-28\n---\n", False, None),
    ("diary is exempt — reached by date, not by alias", "diary/2026-08-28.md",
     "# no frontmatter, on purpose\n", False, None),
    ("tasks.md is exempt — lines, not a record", "tasks.md",
     "# Tasks\n\n- [ ] a line\n", False, None),
    ("a deeply nested record is still reached", "projects/deep/nested/bad.md",
     "# no frontmatter\n", True, "no frontmatter"),
    # The forking version rejected this one, calling a CRLF record frontmatter-less.
    # It has aliases and is findable; the rejection was about bytes, not records.
    ("CRLF endings are endings, not a missing ---", "documents/ok.md",
     "---\r\naliases: [a thing]\r\nupdated: 2026-08-28\r\n---\r\n", False, None),
    ("a record that is only its opening fence", "documents/bad.md",
     "---\n", True, "missing 'aliases:'"),
    # `parent:` is optional, and a dead one is worse than none: the record still
    # reads as belonging somewhere and nothing says otherwise.
    ("no parent: at all is fine — most records have none", "documents/ok.md",
     "---\naliases: [x]\nupdated: 2026-09-05\n---\n", False, None),
    ("parent: resolving to a real record passes", "documents/ok.md",
     "---\naliases: [x]\nparent: \"[[control]]\"\nupdated: 2026-09-05\n---\n",
     False, None),
    ("a bare slug resolves too — the brackets are convention, not syntax",
     "documents/ok.md",
     "---\naliases: [x]\nparent: control\nupdated: 2026-09-05\n---\n", False, None),
    ("parent: pointing at nothing is refused", "documents/bad.md",
     "---\naliases: [x]\nparent: \"[[no-such-record]]\"\nupdated: 2026-09-05\n---\n",
     True, "unresolved 'parent: no-such-record'"),
    ("parent: with no value is refused", "documents/bad.md",
     "---\naliases: [x]\nparent:\nupdated: 2026-09-05\n---\n", True, "empty 'parent:'"),
    # The scratch tree has no sibling archive/, so this can only pass by
    # resolving against the real one — which is exactly what it must not do.
    ("a scratch tree never resolves against the real archive", "documents/bad.md",
     "---\naliases: [x]\nparent: \"[[missing-design]]\"\nupdated: 2026-09-05\n---\n",
     True, "unresolved 'parent: missing-design'"),
]


def run_case(path, body):
    root = tempfile.mkdtemp(prefix="fmcheck-")
    try:
        tree = os.path.join(root, "memory")
        # Every scratch tree also holds one valid record, so a pass means
        # "this one was judged and cleared", not "there was nothing to judge".
        os.makedirs(os.path.join(tree, "documents"), exist_ok=True)
        with open(os.path.join(tree, "documents", "control.md"), "w") as f:
            f.write(GOOD_RECORD)
        target = os.path.join(tree, path)
        os.makedirs(os.path.dirname(target), exist_ok=True)
        with open(target, "w") as f:
            f.write(body)
        r = subprocess.run([CHECK, tree], capture_output=True, text=True, timeout=120)
        return r.returncode != 0, (r.stdout + r.stderr)
    finally:
        shutil.rmtree(root, ignore_errors=True)


def main():
    s = Suite("frontmatter.sh")
    for name, path, body, must_refuse, must_say in CASES:
        refused, out = run_case(path, body)
        verdict = "refused" if refused else "passed"
        want = "refused" if must_refuse else "passed"
        s.expect(name, (verdict, out.strip().replace("\n", " | ")), want,
                 (lambda w: (lambda why: w in why))(must_say) if must_say else None)
    return s.report()


if __name__ == "__main__":
    sys.exit(1 if main() else 0)
