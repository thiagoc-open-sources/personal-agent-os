#!/usr/bin/env python3
"""records-committed.sh — the Stop hook, on both its paths.

Every case builds a throwaway git repository with its own bare origin, so the
real repo is never the project root here and no turn of the user's can be blocked by
anything this does.

The hook commits: a record written during the turn is checked,
committed with the goal line as its message, and pushed to origin/main before
the turn is allowed to end. What it still refuses: a record that would not be
findable, a record on a branch, and a push that did not land. Each refusal is
exercised here, and so is each commit.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _harness import GOOD_RECORD, ROOT, Suite, hook, run  # noqa: E402

HOOK = hook("records-committed.sh")
CHECK_SRC = os.path.join(ROOT, ".claude", "checks", "frontmatter.sh")
_dirs = []


def git(cwd, *args):
    return subprocess.run(("git",) + args, cwd=cwd, capture_output=True,
                          text=True, timeout=60)


def build():
    """A repo whose record trees are clean and level with origin/main."""
    base = tempfile.mkdtemp(prefix="stophook-")
    _dirs.append(base)
    origin, work = os.path.join(base, "origin.git"), os.path.join(base, "work")
    git(base, "init", "-q", "--bare", origin)
    git(base, "clone", "-q", origin, work)
    git(work, "config", "user.email", "test@example.invalid")
    git(work, "config", "user.name", "Test")
    for d in ("memory/documents", "archive", ".claude/checks",
              ".claude/leases"):
        os.makedirs(os.path.join(work, d))
    shutil.copy(CHECK_SRC, os.path.join(work, ".claude", "checks", "frontmatter.sh"))
    for p in ("memory/documents/seed.md", "archive/old.md", "memory/documents/dense.md"):
        with open(os.path.join(work, p), "w") as f:
            f.write(GOOD_RECORD)
    git(work, "add", "-A")
    git(work, "commit", "-qm", "seed")
    git(work, "branch", "-M", "main")
    git(work, "push", "-q", "origin", "main")
    return work


def ask(work, payload=None, raw=None):
    r = run([HOOK], raw if raw is not None else (payload or {}), cwd=work,
            env=dict(os.environ, CLAUDE_PROJECT_DIR=work))
    if r.returncode != 0:
        return ("crashed", (r.stderr or "")[:300])
    out = (r.stdout or "").strip()
    if not out:
        return ("may end", "")
    try:
        d = json.loads(out)
    except Exception:
        return ("unparseable", out[:300])
    if "decision" in d:
        return (d["decision"], d.get("reason", ""))
    # A success line to the user is not a decision: the turn still ends.
    return ("may end", d.get("systemMessage", ""))


def write(work, path, body=GOOD_RECORD):
    p = os.path.join(work, path)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w") as f:
        f.write(body)


def transcript(work, goal):
    """A minimal transcript whose only assistant text carries the goal line."""
    p = os.path.join(os.path.dirname(work), "transcript.jsonl")
    with open(p, "w") as f:
        f.write(json.dumps({"type": "user", "message": {"content": "hey"}}) + "\n")
        f.write(json.dumps({"type": "assistant", "message": {"content": [
            {"type": "text", "text": "▸ Goal — %s\n\nfiled." % goal}]}}) + "\n")
    return p


def conversation(work, records):
    """A scratch transcript from (kind, text) pairs, oldest first."""
    p = os.path.join(os.path.dirname(work), "conversation.jsonl")
    with open(p, "w") as f:
        for kind, text in records:
            content = text if kind == "user" else [{"type": "text", "text": text}]
            f.write(json.dumps({"type": kind, "message": {"content": content}}) + "\n")
    return p


def level(work):
    """True when the work tree is clean and HEAD is on origin/main."""
    clean = not git(work, "status", "--porcelain").stdout.strip()
    ahead = git(work, "rev-list", "origin/main..HEAD").stdout.strip()
    return clean and not ahead


def last_message(work):
    return git(work, "log", "-1", "--format=%s").stdout.strip()


def build_written():
    """A repo with one record written this turn and nothing else."""
    work = build()
    write(work, "memory/documents/told.md")
    return work


def main():
    s = Suite("records-committed.sh")

    work = build()
    s.expect("clean and level with origin/main -> the turn may end", ask(work), "may end")

    write(work, "memory/documents/new.md")
    t = transcript(work, "The OS review · interview, question 4")
    s.expect("a record written during the turn is committed and pushed",
             ask(work, {"transcript_path": t}), "may end")
    s.expect("...and the tree is level with origin/main afterwards",
             ("level" if level(work) else "not level", ""), "level")
    s.expect("...with the goal line's right-hand half as the message",
             (last_message(work), ""), "interview, question 4 — new.md")

    s.expect("...and the user is told what was filed, once",
             ask(build_written()), "may end",
             lambda w: w.startswith("▸ Filed 1 record →") and "pushed" in w)

    nogoal = build()
    write(nogoal, "memory/documents/fact.md")
    s.expect("memory/ is in scope, and with no goal line the files are the message",
             ask(nogoal), "may end")
    s.expect("...message names the file", (last_message(nogoal), ""), "records: fact.md")

    committed = build()
    write(committed, "memory/documents/local.md")
    git(committed, "add", "-A")
    git(committed, "commit", "-qm", "wrote a record")
    s.expect("committed by hand but never pushed -> pushed, turn may end",
             ask(committed), "may end")
    s.expect("...and level afterwards", ("level" if level(committed) else "not level", ""),
             "level")

    moved = build()
    write(moved, "memory/documents/folded.md")
    git(moved, "add", "-A")
    git(moved, "commit", "-qm", "a record to fold")
    git(moved, "push", "-q", "origin", "main")
    os.makedirs(os.path.join(moved, "archive", "documents"), exist_ok=True)
    git(moved, "mv", "memory/documents/folded.md", "archive/documents/folded.md")
    s.expect("a record archived with git mv is committed, not refused",
             ask(moved), "may end")
    s.expect("...and the tree is level with origin/main afterwards",
             ("level" if level(moved) else "not level", ""), "level")

    # A staged deletion is the rename's other half and blocks the turn:
    # `git rm` leaves the path in neither the
    # worktree nor the index, so handing it to `git add` fails exactly as the
    # old side of a rename does.
    deleted = build()
    write(deleted, "memory/documents/doomed.md")
    git(deleted, "add", "-A")
    git(deleted, "commit", "-qm", "a record to delete")
    git(deleted, "push", "-q", "origin", "main")
    git(deleted, "rm", "-q", "memory/documents/doomed.md")
    s.expect("a record deleted with git rm is committed, not refused",
             ask(deleted), "may end")
    s.expect("...and the tree is level with origin/main afterwards",
             ("level" if level(deleted) else "not level", ""), "level")

    # --- the goal line says when it has gone stale ------------------------
    # The commit message comes from the goal line, so a line the user has moved past
    # writes a stale log, which is how
    # "interview, question 1" landed on a commit a dozen turns past it.
    stale = build()
    write(stale, "memory/documents/late.md")
    t = conversation(stale, [
        ("user", "let's do the thing"),
        ("assistant", "▸ Goal — the OS review · interview, question 1"),
        ("user", "next"), ("user", "and this"), ("user", "and now this"),
    ])
    s.expect("a goal line the user has moved past is named on the filing line",
             ask(stale, {"transcript_path": t}), "may end",
             lambda w: "Goal line 3 messages old" in w
             and "interview, question 1" in w)

    fresh = build()
    write(fresh, "memory/documents/prompt.md")
    t = conversation(fresh, [
        ("user", "let's do the thing"),
        ("assistant", "▸ Goal — the OS review · what survives a compaction"),
        ("user", "go"),
    ])
    s.expect("a goal line the user has not moved past says nothing extra",
             ask(fresh, {"transcript_path": t}), "may end",
             lambda w: w.startswith("▸ Filed 1 record →") and "Goal line" not in w)

    staged = build()
    write(staged, "memory/documents/filed.md")
    write(staged, ".claude/hooks/a-fix.sh", "#!/bin/sh\necho fix\n")
    git(staged, "add", "-A", "--", ".claude")
    s.expect("a hand-staged .claude/ file does not ride the record commit",
             ask(staged), "may end")
    s.expect("...the commit holds the record only",
             (git(staged, "log", "-1", "--name-only", "--format=").stdout.strip(), ""),
             "memory/documents/filed.md")
    s.expect("...and the staged fix is still waiting for its pull request",
             (git(staged, "status", "--porcelain").stdout.strip(), ""),
             "A  .claude/hooks/a-fix.sh")

    branched = build()
    git(branched, "checkout", "-q", "-b", "a-session-branch")
    write(branched, "memory/documents/branched.md")
    s.expect("a record dirty on a session branch is refused, not committed",
             ask(branched), "block", lambda w: "on a branch" in w and "branched.md" in w)
    s.expect("...and nothing was committed",
             (last_message(branched), ""), "seed")

    unfindable = build()
    write(unfindable, "memory/documents/unfindable.md", "# no frontmatter at all\n")
    s.expect("a record that would not be findable is refused, named, not committed",
             ask(unfindable), "block",
             lambda w: "would not be findable" in w and "unfindable.md" in w)
    s.expect("...and nothing was committed", (last_message(unfindable), ""), "seed")

    archived = build()
    write(archived, "archive/moved.md")
    s.expect("archive/ is in scope", ask(archived), "may end")
    s.expect("...and committed", ("level" if level(archived) else "not level", ""), "level")

    leasedrepo = build()
    write(leasedrepo, "memory/documents/mine.md")
    write(leasedrepo, "memory/documents/theirs.md")
    with open(os.path.join(leasedrepo, ".claude", "leases", "executor.json"), "w") as f:
        json.dump({"holder": "executor", "paths": ["memory/documents/theirs.md"],
                   "what": "a sweep"}, f)
    s.expect("a leased path is left to its holder; the rest is committed",
             ask(leasedrepo), "may end")
    left = git(leasedrepo, "status", "--porcelain").stdout
    s.expect("...theirs.md still uncommitted, mine.md gone from status",
             ("ok" if "theirs.md" in left and "mine.md" not in left else left, ""), "ok")

    # In live use this hook commits, then the
    # turn-recorder hook writes the transcript in the same Stop batch, so the
    # tree is dirty again by the time the rebase would run. A leased path is
    # the same condition and one this test can hold still: the hook leaves it
    # unstaged by design, so it is dirty at rebase time.
    def dirty_at_rebase(work):
        """A path the hook will not stage, left changed across the whole run."""
        write(work, "memory/documents/leased.md")
        with open(os.path.join(work, ".claude", "leases", "worker.json"), "w") as f:
            json.dump({"holder": "executor", "paths": ["memory/documents/leased.md"],
                       "what": "a background sweep"}, f)

    unmoved = build()
    dirty_at_rebase(unmoved)
    write(unmoved, "memory/documents/mine.md")
    s.expect("a path left dirty at rebase time does not block the push",
             ask(unmoved), "may end")
    s.expect("...and the record reached origin/main",
             ("pushed" if "mine.md" not in git(unmoved, "status", "--porcelain").stdout
              and not git(unmoved, "rev-list", "origin/main..HEAD").stdout.strip()
              else "not pushed", ""), "pushed")

    # main moved under the turn, with no overlap, and a dirty path across the
    # rebase: it autostashes, replays and pushes rather than blocking.
    moved = build()
    origin = os.path.join(os.path.dirname(moved), "origin.git")
    other = tempfile.mkdtemp(prefix="other-")
    _dirs.append(other)
    git(other, "clone", "-q", "-b", "main", origin, "clone")
    clone = os.path.join(other, "clone")
    git(clone, "config", "user.email", "other@example.invalid")
    git(clone, "config", "user.name", "Other")
    write(clone, "memory/documents/from-another-session.md")
    git(clone, "add", "-A")
    git(clone, "commit", "-qm", "another session wrote a record")
    pushed = git(clone, "push", "-q", "origin", "main")
    # Asserted, because a clone that lands on an unborn branch pushes nothing
    # and the case then proves the opposite of what it claims.
    s.expect("the other machine's record is on main before the turn ends",
             ("pushed" if pushed.returncode == 0 else pushed.stderr[:120], ""), "pushed")

    dirty_at_rebase(moved)
    write(moved, "memory/documents/from-the-session.md")
    s.expect("main moved under the turn -> autostashed, rebased and pushed",
             ask(moved), "may end")
    git(moved, "fetch", "-q", "origin", "main")
    on_main = git(moved, "ls-tree", "-r", "--name-only", "origin/main").stdout
    s.expect("...both records on origin/main afterwards",
             ("both" if all(n in on_main for n in
                            ("from-another-session.md", "from-the-session.md"))
              else on_main, ""), "both")
    s.expect("...and the leased path is still the holder's, uncommitted",
             ("held" if "leased.md" in git(moved, "status", "--porcelain").stdout
              else "taken", ""), "held")

    system = build()
    write(system, ".claude/scratch.md", "# a system change, which belongs on a branch\n")
    s.expect("an uncommitted file under .claude/ is none of its business",
             ask(system), "may end")

    # Telemetry rides along on a record commit. On its own it is not a record,
    # and saying "filed 0 records" on a turn that wrote nothing of the user's is
    # flagging nobody asked for.
    telemetry = build()
    write(telemetry, ".claude/telemetry/turns/x.jsonl", "{}\n")
    s.expect("telemetry alone is committed without telling the user anything",
             ask(telemetry), "may end", lambda w: w == "")

    dirty = build()
    write(dirty, "memory/documents/again.md")
    s.expect("stop_hook_active -> it acts at most once",
             ask(dirty, {"stop_hook_active": True}), "may end")
    s.expect("...and did not commit on the second pass",
             (last_message(dirty), ""), "seed")

    s.expect("garbage on stdin still evaluates the tree", ask(work, raw="}{not json"),
             "may end")

    # A repository with no origin at all: the hook must fall through rather
    # than crash. Clean, so there is nothing to push.
    noremote = tempfile.mkdtemp(prefix="noremote-")
    _dirs.append(noremote)
    git(noremote, "init", "-q")
    git(noremote, "config", "user.email", "test@example.invalid")
    git(noremote, "config", "user.name", "Test")
    os.makedirs(os.path.join(noremote, "memory"))
    with open(os.path.join(noremote, "memory", "seed.md"), "w") as f:
        f.write(GOOD_RECORD)
    git(noremote, "add", "-A")
    git(noremote, "commit", "-qm", "seed")
    git(noremote, "branch", "-M", "main")
    s.expect("a repository with no origin/main -> falls through, never crashes",
             ask(noremote), "may end")

    # And when it has something to push and nowhere to push it, the failure is
    # reported in the block rather than swallowed.
    write(noremote, "memory/orphan.md")
    s.expect("a push that cannot land blocks and says so",
             ask(noremote), "block", lambda w: "Could not reach origin" in w)

    n = s.report()
    for d in _dirs:
        shutil.rmtree(d, ignore_errors=True)
    return n


if __name__ == "__main__":
    sys.exit(1 if main() else 0)
