#!/usr/bin/env python3
"""Records committed — a Stop hook. It commits.

A hook that only refused would stop a turn from ending while anything under
the record trees was uncommitted, unpushed, or missing frontmatter, and the
assistant would have to run the write path itself — check, add, commit, pull,
push, one command, one round trip of its attention on every batch of writes.

So the harness commits and pushes, and the assistant only edits, which makes
capture faster. The message comes from the goal line — `▸ Goal — X ·
Y` — which the assistant already writes as a sentence about what the session is
doing, so the log stays readable without a second copy being typed for it. The
right-hand half, what is being done right now, is used when present; the
left-hand half otherwise; the file list when there is no goal line at all.

**It commits at turn end and never before.** A mid-turn commit sweep can commit
a worker's half-written file underneath the worker. Turn end is the one moment
nothing in the main session is half-written, and that is the whole of the
difference.

What it does, in order, when anything under a record tree has changed:

  1. runs the frontmatter check — a record that would not be findable is
     never committed; the turn blocks and names it;
  2. stages the changed record paths, minus anything under an open lease —
     a leased path belongs to the background writer holding it, which commits
     its own;
  3. commits with the goal-line message;
  4. rebases onto origin/main if and only if main has moved, then pushes;
  5. tells the user what it filed, in one line, and never tells the assistant.

Any failure blocks the turn once with the error, so *when the push fails, say
so in the reply* still holds — the reason lands in the block and the assistant
reports it. A rebase that conflicts is aborted, the tree is left as it was, and
the block says which files main moved under, which is the kernel's case for
*take main's version and make the change again*.

**The rebase runs only when origin/main has actually moved, and with
--autostash.** Both halves come from live firing: this
hook commits, and *then* the turn-recorder hook writes the transcript in the
same Stop batch, so the tree is dirty again and an unconditional `git rebase`
refuses before it starts. The turn blocked, the push never ran, and the block
named no files because nothing had diverged.

**It refuses to commit on a branch.** A record never travels on a branch, so a
dirty record tree on anything but main is blocked, not committed.

Scope is memory/ and archive/, plus .claude/telemetry/ which rides along on
whatever record commit comes next. Changes elsewhere under
.claude/ live on a session branch and a pull request and are none of this
hook's business.

It blocks at most once: stop_hook_active means the harness has already
continued the turn because of a stop hook, and blocking again would loop the
session against a failure it cannot fix.

Paths from git are treated as untrusted text: stripped to printable ASCII,
truncated, capped in number before they land in the block.

Contract: hook JSON on stdin, a decision on stdout, always exit 0. A broken
hook must never take the session with it — every failure path here falls
through to a clean stop.
"""

import glob
import json
import os
import re
import subprocess
import sys
import time

RECORD_DIRS = ("memory", "archive")
RIDE_ALONG = (".claude/telemetry",)
MAX_NAMES = 20
MAX_LEN = 160
MARKER = "▸ Goal — "
LEASE_TTL_MIN = int(os.environ.get("LEASE_TTL_MIN", "60"))

# How many of the user's own messages a goal line may be behind before the
# filing line says so. **Measured, not chosen** — against a long live session
# the gap between the user's messages ran from a handful of records to hundreds,
# so records are the wrong unit and one heavy turn would flag a goal that was
# current the whole way through it. The user's messages are the honest unit,
# because a new piece of work is something the user starts. A restated line is
# 0 or 1 message old; a genuinely stale one is about a dozen.
STALE_AFTER = 3

# User records that are not the user typing — the same list the compaction hook
# keeps, and for the same reason: a skill's body, an interruption notice and a
# tool result all arrive as user records, and counting them would make every
# goal line look stale after one busy turn.
NOT_HIM = (
    "<system-reminder>",
    "<local-command-caveat>",
    "<command-name>",
    "<command-message>",
    "<local-command-stdout>",
    "<task-notification>",
    "[SCHEDULED TASK",
    "[Request interrupted",
    "Base directory for this skill:",
    "Caveat: The messages below were generated",
)


def clean(text):
    """Untrusted path in, one harmless line out."""
    text = re.sub(r"[^\x20-\x7e]", "", text).strip()
    return text[:MAX_LEN]


def name_list(lines):
    names = [clean(l) for l in lines if clean(l)]
    shown = names[:MAX_NAMES]
    if len(names) > MAX_NAMES:
        shown.append("... and %d more" % (len(names) - MAX_NAMES))
    return shown


def git(root, *args):
    """Every git call in the write path, with automatic maintenance off.

    `gc.auto=0` is not a tuning knob here, it is the fix for a hang. Over 6700
    loose objects — the default threshold — `git commit` and `git fetch` each
    spawn `git gc --auto`, and `gc.autoDetach` defaults to true, so that gc
    **forks into the background holding the stdout pipe this call is reading**.
    `capture_output` waits for end-of-file on that pipe, not for git to exit, so
    the write path sits there until the gc finishes or the 60s timeout — and the
    harness shows the turn as still running the whole time, long after the push
    returned.

    It does not clear itself. The detached gc is killed when the turn's process
    group goes, so it never finishes packing, the loose count never drops, and
    the next commit fires another one. Measured once: 7523 loose objects,
    against 2091 in-pack and no pack written for days — a gc that had been
    starting and dying repeatedly.

    **Turning it off here does not stop the repository being packed.** Ordinary
    interactive git still runs auto-gc normally; what is excluded is the one
    path that must never block, and the exclusion is in the repository rather
    than in `.git/config` so it survives a clone onto another machine.
    """
    return subprocess.run(
        ("git", "-c", "gc.auto=0") + args,
        cwd=root,
        capture_output=True,
        text=True,
        timeout=60,
    )


def project_root():
    root = os.environ.get("CLAUDE_PROJECT_DIR")
    if root and os.path.isdir(os.path.join(root, ".git")):
        return root
    here = os.path.abspath(__file__)
    return os.path.dirname(os.path.dirname(os.path.dirname(here)))


def changed(root):
    """Every path git sees as changed under the record trees, renames included.

    Returns two lists — **what the commit must name, and what `git add` may be
    handed.** They differ on one case and only one: a rename.

    Porcelain writes `R old -> new` for a rename that is already staged, which
    is the only kind git reports — an unstaged move shows as a deletion and an
    untracked file instead. **The old side of a staged rename must be committed
    and must not be added.** Adding it breaks a fold:
    `git mv memory/x.md archive/x.md` is the archiving move the
    kernel prescribes, and `git add -A -- memory/x.md` afterwards fails with
    *pathspec did not match any files*, because that path is gone from the
    worktree and from the index both. The whole turn blocked and nothing was
    committed. Dropping it from the commit instead is the opposite failure:
    the deletion stays staged, the new file lands, and the record is in two
    trees at once.

    **A staged deletion is the same failure**: removing a batch of
    records in one turn blocks it. `git rm x.md` leaves the path in neither the worktree nor the
    index, so `git add -A -- x.md` fails with the identical pathspec error —
    the rename case above was fixed by looking at renames rather than at what
    the two have in common, which is *a path git can no longer find*. Porcelain
    marks it `D` in the index column, and that is the one signal needed: commit
    it, never add it.
    """
    r = git(root, "status", "--porcelain", "--", *RECORD_DIRS, *RIDE_ALONG)
    if r.returncode != 0 or not r.stdout.strip():
        return [], []
    paths, addable = [], []
    for line in r.stdout.splitlines():
        if not line.strip():
            continue
        index = line[0]
        entry = line[3:]
        if " -> " in entry:
            old, new = entry.split(" -> ", 1)
            paths.extend([old, new])
            addable.append(new)
        elif index == "D":
            # Staged deletion: gone from the worktree and the index both, so
            # `git add` cannot match it. Commit it, never add it.
            paths.append(entry)
        else:
            paths.append(entry)
            addable.append(entry)
    return paths, addable


def unpushed(root):
    r = git(root, "rev-list", "origin/main..HEAD", "--", *RECORD_DIRS)
    if r.returncode != 0 or not r.stdout.strip():
        return []
    return [c[:12] for c in r.stdout.split()][:MAX_NAMES]


def remote_head(root):
    """origin/main as of the fetch a moment ago — the lease the push is held to."""
    r = git(root, "rev-parse", "refs/remotes/origin/main")
    return r.stdout.strip() if r.returncode == 0 else ""


def branch(root):
    r = git(root, "rev-parse", "--abbrev-ref", "HEAD")
    return r.stdout.strip() if r.returncode == 0 else ""


def unfindable(root):
    check = os.path.join(root, ".claude", "checks", "frontmatter.sh")
    if not os.path.isfile(check):
        return []
    r = subprocess.run([check], cwd=root, capture_output=True, text=True, timeout=60)
    if r.returncode == 0:
        return []
    return name_list(r.stdout.splitlines())


def leased(root):
    """Paths under an open lease. A directory lease ends in '/'."""
    out = []
    now = time.time()
    for path in glob.glob(os.path.join(root, ".claude", "leases", "*.json")):
        try:
            if now - os.path.getmtime(path) > LEASE_TTL_MIN * 60:
                continue
            with open(path) as fh:
                data = json.load(fh)
            for p in data.get("paths", []):
                if isinstance(p, str) and p:
                    out.append(p)
        except Exception:
            continue
    return out


def under_lease(path, leases):
    for l in leases:
        if l.endswith("/"):
            if path.startswith(l):
                return True
        elif path == l:
            return True
    return False


def last_goal(path):
    """The goal line as last written, and the record it was written at.

    Read from assistant reply text only — never from tool calls or results,
    which is how anti-drift once reported its own source code as the goal.

    The position is what makes the staleness measurable. Without it the commit
    message is taken from the line and nothing can say how old the line was
    when it was taken, which is the whole failure: *interview, question 1* on a
    commit a dozen turns past that question, and nobody able to see it but the user.
    """
    goal, at = None, None
    with open(path, "r", errors="replace") as fh:
        for pos, line in enumerate(fh, 1):
            try:
                rec = json.loads(line)
            except Exception:
                continue
            if rec.get("type") != "assistant":
                continue
            content = rec.get("message", {}).get("content")
            texts = []
            if isinstance(content, str):
                texts = [content]
            elif isinstance(content, list):
                texts = [b.get("text", "") for b in content
                         if isinstance(b, dict) and b.get("type") == "text"]
            for text in texts:
                for one in (text or "").splitlines():
                    one = one.strip()
                    if one.startswith(MARKER) and one[len(MARKER):].strip():
                        goal, at = one[len(MARKER):].strip(), pos
    return goal, at


def messages_since(path, at):
    """How many of the user's own messages have arrived since record `at`."""
    if not at:
        return 0
    seen = 0
    with open(path, "r", errors="replace") as fh:
        for pos, line in enumerate(fh, 1):
            if pos <= at:
                continue
            try:
                rec = json.loads(line)
            except Exception:
                continue
            if rec.get("type") != "user":
                continue
            content = rec.get("message", {}).get("content")
            blocks = []
            if isinstance(content, str):
                blocks = [content]
            elif isinstance(content, list):
                # tool_result blocks live in user records and are not the user
                blocks = [b.get("text", "") for b in content
                          if isinstance(b, dict) and b.get("type") == "text"]
            for text in blocks:
                text = (text or "").strip()
                if text and not text.startswith(NOT_HIM):
                    seen += 1
                    break
    return seen


def message(goal, paths):
    files = []
    for p in paths:
        if p.startswith(RIDE_ALONG):
            continue
        # A move names one record, not two: both sides of it carry the same
        # basename, and `x.md, x.md` reads as a mistake in the log.
        name = os.path.basename(p)
        if name not in files:
            files.append(name)
    names = ", ".join(files[:6])
    if len(files) > 6:
        names += ", +%d" % (len(files) - 6)
    if goal:
        halves = [h.strip() for h in goal.split("·", 1)]
        head = halves[1] if len(halves) == 2 and halves[1] else halves[0]
        head = " ".join(head.split())[:120]
        return "%s — %s" % (head, names) if names else head
    return "records: %s" % names if names else "records"


def block(parts):
    print(json.dumps({"decision": "block", "reason": "\n\n".join(parts)}))


def filed(paths, head, goal=None, stale=0):
    """One line to the user, on success — never to the assistant.

    The write path used to end with the assistant saying it had filed. This
    hook took the work and not the report, and records started landing with
    nothing on screen at all: a commit and push with no tool call and no word to
    the user.

    The assistant cannot cover this. A Stop hook runs after the reply is
    written, so anything the reply said about the commit would be a claim about
    something that had not happened yet.

    **This line and nothing else** — no note carried into the next turn, no
    second telling. So it says what was filed and stops.

    **One clause is added to it, and only when it is true.** The commit message
    comes from the goal line, so a stale line writes a stale log — and without
    this nothing says when that has happened. The clause names how many of the
    user's messages the line is behind and quotes it, at the moment it is being
    used to label the history. It is not a nag at the assistant: both of them read
    the same line, and neither has to have *noticed* anything for the next
    commit to be right. Below the threshold it says nothing at all, which is
    most turns and is what keeps the line above the only thing said.
    """
    records = [p for p in paths if p.startswith(RECORD_DIRS)]
    if not records:
        return
    line = "▸ Filed %d record%s → %s, pushed." % (
        len(records), "" if len(records) == 1 else "s", head[:7])
    if goal and stale >= STALE_AFTER:
        line += " Goal line %d messages old — %s" % (stale, clean(goal))
    print(json.dumps({"systemMessage": line}))


def main():
    try:
        payload = json.load(sys.stdin)
    except Exception:
        payload = {}

    if payload.get("stop_hook_active"):
        return

    # Read once, used twice: the goal line writes the commit message, and how
    # far behind it is writes the clause on the filing line.
    transcript = payload.get("transcript_path") or ""
    goal, at, stale = None, None, 0
    if transcript:
        try:
            goal, at = last_goal(transcript)
            stale = messages_since(transcript, at)
        except Exception:
            goal, at, stale = None, None, 0

    root = project_root()

    try:
        dirty, addable = changed(root)
        ahead = unpushed(root)
    except Exception:
        return

    if not (dirty or ahead):
        return

    try:
        current = branch(root)
    except Exception:
        current = ""

    records_dirty = [p for p in dirty if p.startswith(RECORD_DIRS)]

    if current and current != "main":
        if not (records_dirty or ahead):
            return  # telemetry alone on a branch waits for the next record commit on main
        block([
            "Records on a branch — %s. A record never travels on a branch, "
            "whatever its size, so nothing was committed." % clean(current),
            "Uncommitted or unpushed under memory/ or archive/:\n  "
            + "\n  ".join(name_list(records_dirty) + ahead),
            "Move the record changes to main and end the turn again.",
        ])
        return

    if records_dirty:
        try:
            broken = unfindable(root)
        except Exception:
            broken = []
        if broken:
            block([
                "Records that would not be findable — nothing was committed:\n  "
                + "\n  ".join(broken),
                "Give each one frontmatter with a non-empty aliases list and an "
                "updated date, then end the turn again.",
            ])
            return

    try:
        leases = leased(root)
    except Exception:
        leases = []
    to_stage = [p for p in dirty if not under_lease(p, leases)]

    to_add = [p for p in addable if not under_lease(p, leases)]

    if to_stage:
        if to_add:
            r = git(root, "add", "-A", "--", *to_add)
            if r.returncode != 0:
                block(["git add failed — nothing was committed:\n" + clean(r.stderr)])
                return
        # **Both of these name their paths, and that is the point.** A bare
        # `commit` takes the whole index, so anything staged by hand rides into
        # a record commit going straight to `main` — which is how `.claude/`,
        # whose every change is owed a pull request, can reach `main` without
        # one. It nearly did: a hook fix was staged when a fold
        # committed. The same scoping on `diff --cached` keeps the *should we
        # commit* question about records rather than about whatever else is
        # sitting in the index.
        r = git(root, "diff", "--cached", "--quiet", "--", *to_stage)
        if r.returncode == 1:
            msg = message(goal, to_stage)
            r = git(root, "commit", "-q", "-m", msg, "--", *to_stage)
            if r.returncode != 0:
                block(["git commit failed — the write is still in the tree:\n"
                       + clean(r.stderr)])
                return

    # `+main:refs/remotes/origin/main` rather than a bare `origin main`: the
    # latter updates FETCH_HEAD and can leave refs/remotes/origin/main stale,
    # and every decision below — has main moved, what does it hold — is read
    # off that ref. Stale, it says main has not moved, the rebase is skipped,
    # and the push goes out non-fast-forward. A bare repository accepts that by
    # default and the other machine's commit is gone. Found by the test,
    # not by losing a record.
    r = git(root, "fetch", "-q", "origin", "+main:refs/remotes/origin/main")
    if r.returncode != 0:
        block([
            "Could not reach origin — committed locally, not pushed:\n"
            + clean(r.stderr.strip().splitlines()[-1] if r.stderr.strip() else "no output"),
            "The record is not on origin/main and does not exist for the next "
            "session or for another session. Say so in the reply.",
        ])
        return

    # Only when origin/main actually moved. A rebase run for its own sake is
    # not free: the turn-recorder hook writes the transcript in this same Stop
    # batch, *after* the commit above, so the tree is dirty again by the time
    # this line is reached and `git rebase` refuses outright — which is how the
    # first live firing committed and then reported a conflict
    # with no files in it. Nothing had moved; the rebase simply had nothing to
    # rebase and could not run anyway.
    if git(root, "merge-base", "--is-ancestor", "origin/main", "HEAD").returncode != 0:
        # --autostash for the same reason: whatever a later Stop hook has
        # already written is set aside and put back, so a real divergence is
        # replayed on top of main rather than blocked by an unrelated file.
        r = git(root, "rebase", "-q", "--autostash", "origin/main")
        if r.returncode != 0:
            git(root, "rebase", "--abort")
            conflict = git(root, "diff", "--name-only", "HEAD", "origin/main", "--",
                           *RECORD_DIRS)
            moved = name_list(conflict.stdout.splitlines()) if conflict.returncode == 0 else []
            block([
                "The commit landed locally but main moved under it and the rebase "
                "did not apply. The tree is as it was.",
                ("Files where main and this commit differ:\n  " + "\n  ".join(moved))
                if moved else
                "No record file differs between main and this commit, so the "
                "conflict is outside the record trees.",
                "Take main's version of each and make the change again on top of "
                "it — never hand-merge — then end the turn again. Say so in the reply.",
            ])
            return

    # --force-with-lease is a refusal, not a force: it pushes only while
    # origin/main is still what was just fetched and rebased onto. A bare
    # repository does not refuse a non-fast-forward push on its own, so this is
    # the only thing standing between a stale read and an overwritten main.
    staged = list(to_stage)
    r = git(root, "push", "-q", "--force-with-lease=main:%s" % remote_head(root),
            "origin", "HEAD:main")
    if r.returncode != 0:
        block([
            "Committed locally but the push to origin/main failed:\n"
            + clean(r.stderr.strip().splitlines()[-1] if r.stderr.strip() else "no output"),
            "The record is not on origin/main and does not exist for the next "
            "session or for another session. Say so in the reply.",
        ])
        return

    filed(staged, git(root, "rev-parse", "HEAD").stdout.strip(), goal, stale)


if __name__ == "__main__":
    try:
        main()
    except Exception:
        pass
    sys.exit(0)
