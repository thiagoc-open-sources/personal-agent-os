#!/usr/bin/env python3
"""Anti-drift — a SessionStart hook, on every source.

**It has two modes, and the source decides.** After a compaction it reports
everything below. On `startup`, `resume` and `clear` it reports the tree and
nothing else.

**Why the tree runs on every start.** Compaction is expensive — a large
window means an enormous transcript to summarise — and the OS already has a
better handoff than any synthesis the harness will produce: a live thread's
`## Resuming` section, written on purpose. So the boundary is `/clear`, not
compaction. That only works if clearing costs nothing, and the one thing a
fresh context cannot derive from a record is the state of the repository:
which branch, what is uncommitted, what has not reached `origin/main`.
**Everything else here is the conversation, and a cleared session has no
conversation to read.** Without it, a session opening with modified hook files
in the tree has to run `git status` by hand to know they are a pull request in
flight rather than drift.

**The tree also names any system citation that has fallen into `archive/`.**
It is the same class of fact: something true of the repository that no record
states and no conversation carries. A fold can leave the kernel or a skill
pointing at a record the fold had just archived, and the fold turn cannot
repair it — `.claude/` reaches `main` only through a pull request. So it is
reported at the start of a session that can open one, and never blocks
anything.

The rest of this applies to the compaction path.

It states facts. It never instructs. That distinction is the whole reason this
is safe where a capture sweep would not be: its payload would be an
imperative — "re-read the last 10 turns and file what fired" — an instruction
to go and fetch material, and after a /clear it pointed at the conversation the
clear had ended. A statement cannot reach outside the current context because
it does not reach anywhere.

It keeps no state. Everything derives from transcript_path, which every
invocation is handed, so the measurement inherits the session's lifetime
exactly. No counter file, no session id, nothing that outlives a /clear.

It writes nothing. Not to the records, not to disk.

**It reads two things, and neither is sufficient alone.** That was found by
trying to remove one of them.

The `▸ Goal —` line is a **synthesis** — deliberately written to say what the
session is for. Nothing derived reproduces it. It rests on discipline, and
discipline can fail: one goal line written, never restated across a dozen turns
and several separate pieces of work.

So the obvious move was to drop the marker and derive the goal from **the
user's own messages**, which need no discipline and cannot be forgotten. Run
against a real working transcript, that produced terse approvals ("do all of
them", "go ahead with the second one") pointing at context the compaction had
just deleted. Ground truth, and useless on its own. The
assistant's last reply was tried too and was a transitional sentence.

So both are reported: the goal line for what the session is for, the user's
messages for what was actually asked, and when the
line is missing the messages are the floor rather than nothing at all. Before
this, a session with no goal line was told only that drift detection was off.

**Tool results are not the user.** A user record carries tool output as well as
typed messages, and so do the harness's own command wrappers and reminders.
Counting those as the user's words is the same fault the goal reader has when it
matches the marker inside a tool call that quotes it — which is how this hook
once reported its own source code as the goal.

Contract: hook JSON on stdin, facts on stdout, always exit 0. A broken hook
must never take the session with it.
"""

import json
import os
import re
import subprocess
import sys

MARKER = "▸ Goal — "
RECORD_DIRS = ("memory", "archive")

# The sources that are a session beginning rather than a context being
# replaced. Named rather than inferred from "not compact": an unrecognised or
# missing source falls through to the full report, because saying too much is
# survivable and saying nothing after a compaction is not.
SESSION_START = ("startup", "resume", "clear")
SHOW_PATHS = 4    # named paths per line; the block has to stay small
SHOW = 4          # how many of the user's messages to read back
MAX_LEN = 300     # per message; the block this lands in has to stay small

# Wrappers the harness puts in user records. None of them is the user typing, and
# every one of them was found by counting what actually repeats across the
# transcripts on this machine rather than by guessing at the format. The two
# that matter most are the commonest: a skill's whole body arrives as a user
# record, and so does the interruption notice.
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


def his_messages(path):
    """(record number, what the user typed) oldest first.

    The record number counts every line of the transcript, not only the user's, so it
    is directly comparable with the total length below.
    """
    with open(path, "r", errors="replace") as fh:
        for pos, line in enumerate(fh, 1):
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
                for block in content:
                    # tool_result blocks live in user records and are not the user
                    if isinstance(block, dict) and block.get("type") == "text":
                        blocks.append(block.get("text", ""))
            for text in blocks:
                text = (text or "").strip()
                if not text or text.startswith(NOT_HIM):
                    continue
                yield pos, text


def last_goal(path):
    """The last goal stated, and the record it was stated at.

    Read from assistant *reply text only* — never from tool calls or tool
    results. Grepping the raw transcript matches the marker wherever it
    appears, including inside a tool call that happens to quote it, which is
    how this hook once reported its own source code as the goal.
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
                    if one.startswith(MARKER):
                        stated = one[len(MARKER):].strip()
                        if stated:
                            goal, at = stated, pos
    return goal, at


def project_root():
    root = os.environ.get("CLAUDE_PROJECT_DIR")
    if root and os.path.isdir(os.path.join(root, ".git")):
        return root
    here = os.path.abspath(__file__)
    return os.path.dirname(os.path.dirname(os.path.dirname(here)))


def git(root, *args):
    return subprocess.run(("git",) + args, cwd=root, capture_output=True,
                          text=True, timeout=20)


def tree():
    """What the working tree holds that the conversation no longer says.

    **The gap this closes was found by hitting it.** A session was
    asked whether it could survive a compaction; the design work was fully
    recoverable, because its `## Resuming` sections were current, and the state
    of the repository itself was in no record anywhere — two open pull
    requests, a hook fix live in the working tree and not on `main`, a session
    branch. A session landing after a compaction would have found uncommitted
    `.claude/` changes and no way to read them as anything but drift.

    **The tree is what survives a compaction physically and invisibly.** Every
    other source here is the conversation, and the conversation is the thing
    that was just deleted. This is local, needs no network, and states facts in
    exactly the sense the rest of this hook does — what is there, never what to
    do about it.
    """
    lines = []
    try:
        root = project_root()
    except Exception:
        return lines

    def names(paths):
        shown = [p for p in paths[:SHOW_PATHS]]
        if len(paths) > SHOW_PATHS:
            shown.append("+%d more" % (len(paths) - SHOW_PATHS))
        return ", ".join(shown)

    try:
        r = git(root, "rev-parse", "--abbrev-ref", "HEAD")
        head = r.stdout.strip() if r.returncode == 0 else ""
    except Exception:
        return lines
    if not head:
        return lines

    on = "▸ The tree — on %s" % head
    if head != "main":
        on += "; a record never travels on a branch"
    lines.append(on + ".")

    try:
        # -uall: git collapses an untracked directory to `?? .claude/`, and a
        # directory name says nothing about what is in it. The whole value of
        # these lines is the file names.
        r = git(root, "status", "--porcelain", "-uall")
        entries = [l[3:] for l in r.stdout.splitlines() if l.strip()] \
            if r.returncode == 0 else []
    except Exception:
        entries = []
    entries = [e.split(" -> ", 1)[-1] for e in entries]

    records = [e for e in entries if e.startswith(RECORD_DIRS)]
    system = [e for e in entries
              if e.startswith(".claude/") and not e.startswith(".claude/telemetry")]
    if records:
        lines.append("▸ Uncommitted records — %s." % names(records))
    if system:
        lines.append(
            "▸ Uncommitted under .claude/ — %s. Changes there travel by pull "
            "request, so these are either in flight or unfiled." % names(system))
    if not records and not system:
        lines.append("▸ Nothing uncommitted under the record trees or .claude/.")

    try:
        r = git(root, "rev-list", "--count", "origin/main..HEAD")
        ahead = r.stdout.strip() if r.returncode == 0 else ""
    except Exception:
        ahead = ""
    if ahead and ahead.isdigit() and int(ahead) > 0:
        lines.append("▸ %s commit(s) not on origin/main." % ahead)

    try:
        stranded = stranded_citations(root)
    except Exception:
        stranded = {}
    if stranded:
        named = ", ".join(
            "%s (%s)" % (slug, names(sorted(where)))
            for slug, where in sorted(stranded.items())[:SHOW_PATHS])
        if len(stranded) > SHOW_PATHS:
            named += ", +%d more" % (len(stranded) - SHOW_PATHS)
        lines.append(
            "▸ %d system citation(s) point into archive/ — %s. The record "
            "folded and the citation did not follow; it belongs on the anchor, "
            "and that is a pull request." % (len(stranded), named))

    return lines


SYSTEM_ROOTS = ("CLAUDE.md", "doors", ".claude")
WIKILINK = re.compile(r"\[\[([a-z0-9][a-z0-9-]*)\]\]")


def stranded_citations(root):
    """System citations whose record now exists only in `archive/`.

    **The failure this names happened three times in three days.** A fold moves
    a record to `archive/` and every citation of it from the system — the
    kernel, a door file, a skill — is left pointing at the copy the fold froze.
    Three separate fixes each repaired one or more by hand, and nothing looked
    for them: the fold turn cannot fix them anyway, because `.claude/` reaches
    `main` only through a pull request. So this reports, and never blocks.

    **Only archive-only slugs are reported, and that is the whole filter.** A
    slug resolving nowhere is a placeholder or a typo — `[[link]]` and
    `[[design-name]]` in the templates, `[[no-such-record]]` in the frontmatter
    check's own fixtures — and reporting those would bury the two that matter
    under four that never will. **A slug that resolves in `memory/` is fine
    wherever it also appears.**

    **Wikilinks only, never paths.** The test suites and the hook comments
    carry example paths under `memory/` and `archive/` that name nothing real
    on purpose, and no filter separates a fixture from a citation without a
    list that would itself go stale.
    """
    live, archived = set(), set()
    for tree, into in ((os.path.join(root, "memory"), live),
                       (os.path.join(root, "archive"), archived)):
        for dirpath, _, filenames in os.walk(tree):
            for name in filenames:
                if name.endswith(".md"):
                    into.add(name[:-3])

    hits = {}
    for rel in SYSTEM_ROOTS:
        path = os.path.join(root, rel)
        walk = [(os.path.dirname(path), None, [os.path.basename(path)])] \
            if os.path.isfile(path) else os.walk(path)
        for dirpath, _, filenames in walk:
            if os.sep + "telemetry" in dirpath + os.sep:
                continue
            for name in filenames:
                if not name.endswith((".md", ".sh", ".py")):
                    continue
                full = os.path.join(dirpath, name)
                try:
                    with open(full, encoding="utf-8", errors="replace") as fh:
                        text = fh.read()
                except OSError:
                    continue
                for slug in WIKILINK.findall(text):
                    if slug in archived and slug not in live:
                        hits.setdefault(slug, set()).add(
                            os.path.relpath(full, root))
    return hits


def flatten(text):
    """One line, bounded. A hook's output shares the block with everything else."""
    text = " ".join(text.split())
    if len(text) > MAX_LEN:
        text = text[:MAX_LEN - 1].rstrip() + "…"
    return text


def main():
    try:
        payload = json.load(sys.stdin)
    except Exception:
        payload = {}

    transcript = payload.get("transcript_path") or ""
    source = payload.get("source") or "unknown"

    if source in SESSION_START:
        # Tree only. A session that has just begun has no conversation to read
        # back, and the goal-and-messages block would be a paragraph saying so
        # at the top of every session.
        try:
            lines = tree()
        except Exception:
            lines = []
        if lines:
            print("\n".join(lines))
        return 0

    asks, size, goal, at = [], None, None, None
    if transcript:
        try:
            asks = list(his_messages(transcript))
        except Exception:
            asks = []
        try:
            goal, at = last_goal(transcript)
        except Exception:
            goal, at = None, None
        try:
            with open(transcript, "rb") as fh:
                size = sum(1 for _ in fh)
        except Exception:
            size = None

    out = ["▸ Context was compacted (source: %s)." % source]

    # The synthesis: what the session is for, as it was last stated.
    out.append("▸ Goal on record — %s" % (goal if goal else "unset"))
    if goal and at is not None and size:
        out.append(
            "▸ Written at record %d of %d — %d records of work have happened "
            "since it was last restated." % (at, size, max(size - at, 0))
        )
    elif not goal:
        out.append(
            "▸ No goal line was written. The user's messages below are all there is."
        )

    # The ground truth: what the user actually asked for. Terse on its own — these
    # are often approvals — which is why it accompanies the goal rather than
    # replacing it.
    if asks:
        recent = asks[-SHOW:]
        out.append(
            "▸ What the user asked for, oldest first — %d of the user's %d messages:"
            % (len(recent), len(asks))
        )
        for pos, text in recent:
            since = " (%d records ago)" % max(size - pos, 0) if size else ""
            out.append("    · %s%s" % (flatten(text), since))
    else:
        out.append(
            "▸ No messages from the user found in the transcript. Nothing can be "
            "said about what this session is for."
        )

    out.append(
        "▸ Transcript length at compaction — %s records."
        % (size if size is not None else "unreadable")
    )

    try:
        out.extend(tree())
    except Exception:
        pass

    print("\n".join(out))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception:
        sys.exit(0)
