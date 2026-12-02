#!/usr/bin/env python3
"""anti-drift.sh — what a compacted session is told about why it exists.

Every case builds its own scratch transcript. The real transcripts under
~/.claude/projects are never the argument, so nothing here reads a conversation.

This hook has no refusal path — it states facts and never instructs, which is
the property that makes it safe. So what is tested is the opposite: that it
reports both of the things a compacted session needs and confuses neither with
anything else.

**Both, because neither is sufficient alone.** The goal line is the synthesis
and rests on discipline. The user's messages need no discipline and are frequently
terse approvals — *do all of them*, *proceed* — that point at context the
compaction has just deleted. Removing either one was tried and was wrong.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _harness import Suite, hook, run  # noqa: E402

HOOK = hook("anti-drift.sh")
_dirs = []


def transcript(records):
    """A scratch .jsonl. Each record is (type, content)."""
    d = tempfile.mkdtemp(prefix="antidrift-")
    _dirs.append(d)
    path = os.path.join(d, "transcript.jsonl")
    with open(path, "w") as f:
        for kind, content in records:
            f.write(json.dumps({"type": kind, "message": {"content": content}}) + "\n")
    return path


def ask(path, source="compact", raw=None, root=None):
    env = dict(os.environ, CLAUDE_PROJECT_DIR=root) if root else None
    r = run([HOOK], raw if raw is not None else
            {"transcript_path": path, "source": source}, env=env)
    return r.returncode, (r.stdout or "")


def repo():
    """A scratch repository with an origin, so the tree lines have something
    real to read. The project's own repository is never the argument here."""
    base = tempfile.mkdtemp(prefix="antidrift-repo-")
    _dirs.append(base)
    origin, work = os.path.join(base, "origin.git"), os.path.join(base, "work")
    subprocess.run(["git", "init", "-q", "--bare", origin], check=True)
    subprocess.run(["git", "clone", "-q", origin, work], check=True)
    for k, v in (("user.email", "t@example.com"), ("user.name", "T")):
        subprocess.run(["git", "config", k, v], cwd=work, check=True)
    os.makedirs(os.path.join(work, "memory", "documents"))
    open(os.path.join(work, "memory", "documents", "seed.md"), "w").write("seed\n")
    subprocess.run(["git", "add", "-A"], cwd=work, check=True)
    subprocess.run(["git", "commit", "-qm", "seed"], cwd=work, check=True)
    subprocess.run(["git", "branch", "-M", "main"], cwd=work, check=True)
    subprocess.run(["git", "push", "-q", "origin", "main"], cwd=work, check=True)
    return work


def usr(text):
    return ("user", text)


def me(text):
    return ("assistant", [{"type": "text", "text": text}])


def main():
    s = Suite("anti-drift.sh")

    # --- it reads the user's words, oldest first ---------------------------------
    t = transcript([usr("first thing"), me("working"), usr("second thing"),
                    me("done"), usr("third thing")])
    rc, out = ask(t)
    s.assert_("exits 0", rc == 0, "exit %d" % rc)
    s.assert_("reports the user's messages", "third thing" in out and "first thing" in out)
    s.assert_("oldest first", out.index("first thing") < out.index("third thing"))
    s.assert_("says how far back each one was", "records ago" in out)
    s.assert_("reports the transcript length", "5 records" in out)
    s.assert_("does not report the assistant's own text", "working" not in out)

    # --- the harness's own records are not the user ----------------------------
    # Each of these was found by counting what repeats across real transcripts.
    NOISE = [
        "<system-reminder>a reminder</system-reminder>",
        "<local-command-caveat>Caveat: The messages below were generated</local-command-caveat>",
        "<command-name>/clear</command-name>",
        "<command-message>close</command-message>",
        "<local-command-stdout>output</local-command-stdout>",
        "<task-notification>an agent finished</task-notification>",
        "[Request interrupted by user]",
        "Base directory for this skill: /home/user/os/.claude/skills/close",
        "[SCHEDULED TASK - AUTOMATED FIRING OF A CONFIGURED PROMPT]",
    ]
    for noise in NOISE:
        t = transcript([usr("the real ask"), usr(noise)])
        _, out = ask(t)
        label = noise.split(">")[0][:38]
        s.assert_("not counted as the user: %s" % label,
                  "the real ask" in out and noise[:24] not in out)

    # --- a tool result lives in a user record and is not the user --------------
    d = tempfile.mkdtemp(prefix="antidrift-tool-")
    _dirs.append(d)
    path = os.path.join(d, "t.jsonl")
    with open(path, "w") as f:
        f.write(json.dumps({"type": "user",
                            "message": {"content": "the real ask"}}) + "\n")
        f.write(json.dumps({"type": "user", "message": {"content": [
            {"type": "tool_result", "content": "SECRET TOOL OUTPUT"}]}}) + "\n")
    _, out = ask(path)
    s.assert_("a tool result is not the user", "the real ask" in out
              and "SECRET TOOL OUTPUT" not in out)

    # --- it stays small, whatever the user wrote --------------------------------
    t = transcript([usr("x" * 5000)])
    _, out = ask(t)
    s.assert_("a very long message is truncated", len(out) < 1200 and "…" in out)
    t = transcript([usr("a\nmultiline\nask")])
    _, out = ask(t)
    s.assert_("newlines are flattened", "a multiline ask" in out)
    t = transcript([usr("ask %d" % i) for i in range(40)])
    _, out = ask(t)
    s.assert_("only the last few are read back",
              "ask 39" in out and "ask 20" not in out)

    # --- the goal line: the synthesis the user's messages cannot reproduce -------
    GOAL = "▸ Goal — the general thing · the current thing"
    t = transcript([usr("do the work"), me(GOAL), me("done"),
                    usr("more"), me("more done")])
    _, out = ask(t)
    s.assert_("the goal line is reported",
              "the general thing · the current thing" in out)
    s.assert_("and how stale it is", "records of work have happened" in out)
    s.assert_("alongside the user's messages, not instead of them", "do the work" in out)

    t = transcript([me("▸ Goal — first goal"), me("x"), me("▸ Goal — second goal")])
    _, out = ask(t)
    s.assert_("the last goal wins", "second goal" in out and "first goal" not in out)

    # The fault this hook shipped with once: the marker inside a tool call
    # that quoted it, which made it report its own source code as the goal.
    d = tempfile.mkdtemp(prefix="antidrift-quoted-")
    _dirs.append(d)
    p = os.path.join(d, "t.jsonl")
    with open(p, "w") as f:
        f.write(json.dumps({"type": "assistant", "message": {"content": [
            {"type": "tool_use", "input": {"content": "▸ Goal — quoted in a tool call"}}]}}) + "\n")
        f.write(json.dumps({"type": "user", "message": {"content": [
            {"type": "tool_result", "content": "▸ Goal — quoted in a result"}]}}) + "\n")
    _, out = ask(p)
    s.assert_("a marker quoted inside a tool call is not the goal",
              "quoted in a tool call" not in out and "quoted in a result" not in out)

    t = transcript([usr("an ask"), me("no marker anywhere")])
    _, out = ask(t)
    s.assert_("no goal line is stated plainly, and the user's messages are the floor",
              "No goal line was written" in out and "an ask" in out)

    # --- nothing to say, said plainly -------------------------------------
    t = transcript([me("only the assistant spoke")])
    _, out = ask(t)
    s.assert_("no messages from the user is stated, not guessed",
              "No messages from the user" in out)

    # --- the tree, which is what a compaction cannot delete ---------------
    # Everything above is read from the conversation, and the conversation is
    # what has just been deleted. The repository is the one source that
    # survives a compaction physically and says nothing about itself.
    t = transcript([usr("carry on")])

    clean_repo = repo()
    rc, out = ask(t, root=clean_repo)
    s.assert_("a clean tree is stated as clean",
              rc == 0 and "on main" in out
              and "Nothing uncommitted" in out)

    dirty = repo()
    open(os.path.join(dirty, "memory", "documents", "written.md"), "w").write("x\n")
    os.makedirs(os.path.join(dirty, ".claude", "hooks"), exist_ok=True)
    open(os.path.join(dirty, ".claude", "hooks", "a-fix.sh"), "w").write("x\n")
    rc, out = ask(t, root=dirty)
    s.assert_("an uncommitted record is named",
              rc == 0 and "written.md" in out and "Uncommitted records" in out)
    s.assert_("an uncommitted .claude/ change is named as pull-request work",
              rc == 0 and "a-fix.sh" in out and "pull" in out)

    branched = repo()
    subprocess.run(["git", "checkout", "-q", "-b", "session/x"], cwd=branched)
    rc, out = ask(t, root=branched)
    s.assert_("a session branch is stated, with what it means for records",
              rc == 0 and "session/x" in out and "never travels on a branch" in out)

    ahead = repo()
    open(os.path.join(ahead, "memory", "documents", "local.md"), "w").write("x\n")
    subprocess.run(["git", "add", "-A"], cwd=ahead)
    subprocess.run(["git", "commit", "-qm", "local only"], cwd=ahead)
    rc, out = ask(t, root=ahead)
    s.assert_("a commit that never reached origin/main is counted",
              rc == 0 and "not on origin/main" in out)

    s.assert_("a payload with no repository still speaks",
              ask(t, root="/nonexistent")[0] == 0)

    # --- a session that has just begun is told the tree, and only that ------
    # `/clear` is the boundary rather than compaction,
    # because a live thread's `## Resuming` is a better handoff than any
    # synthesis. That only holds if clearing costs nothing, and the tree is the
    # one thing a fresh context cannot read out of a record. The rest of this
    # hook is the conversation, and a cleared session has none.
    fresh = repo()
    started = transcript([usr("something the user asked earlier"),
                          me("▸ Goal — a thing · doing it")])
    for src in ("startup", "resume", "clear"):
        rc, out = ask(started, source=src, root=fresh)
        s.assert_("%s: states the tree" % src,
                  rc == 0 and "The tree — on main" in out)
        s.assert_("%s: says nothing about a compaction" % src,
                  "compacted" not in out)
        s.assert_("%s: does not read the conversation back" % src,
                  "Goal on record" not in out
                  and "something the user asked earlier" not in out)

    rc, out = ask(started, source="compact", root=fresh)
    s.assert_("compact still gets the whole report",
              rc == 0 and "compacted" in out and "Goal on record" in out
              and "The tree — on main" in out)

    rc, out = ask(started, source="mystery", root=fresh)
    s.assert_("an unrecognised source falls through to the full report",
              rc == 0 and "compacted" in out)

    s.assert_("a session start with no repository still exits 0",
              ask(started, source="clear", root="/nonexistent")[0] == 0)

    # --- system citations that fell into archive/ --------------------------
    # The failure: a fold moves a record to `archive/` and the kernel, a door
    # or a skill is left citing it. It happened three times in three days and
    # nothing looked for it. The fold turn cannot fix it either, because
    # `.claude/` reaches `main` only through a pull request — so this reports
    # and never blocks.
    cited = repo()
    os.makedirs(os.path.join(cited, "archive", "documents"))
    # repo() already seeds memory/documents, so this must tolerate it
    # being there already.
    os.makedirs(os.path.join(cited, "memory", "documents"), exist_ok=True)
    os.makedirs(os.path.join(cited, "doors"))
    os.makedirs(os.path.join(cited, ".claude", "skills", "assist"))
    os.makedirs(os.path.join(cited, ".claude", "templates"))
    open(os.path.join(cited, "archive", "documents", "folded-thing.md"), "w").write("x\n")
    open(os.path.join(cited, "memory", "documents", "live-thing.md"), "w").write("x\n")
    open(os.path.join(cited, "CLAUDE.md"), "w").write(
        "Full design in [[folded-thing]].\nAlso [[live-thing]] and [[link]].\n")

    rc, out = ask(started, source="clear", root=cited)
    s.assert_("names a kernel citation whose record is only in archive/",
              rc == 0 and "point into archive/" in out and "folded-thing" in out)
    s.assert_("names the file the citation is in", "CLAUDE.md" in out)
    s.assert_("says it belongs on the anchor and is a pull request",
              "anchor" in out and "pull request" in out)
    # Scoped to the citations line: the uncommitted-records line names these
    # same scratch files, because nothing in this repo is committed.
    def citations(text):
        return next((l for l in text.splitlines()
                     if "point into archive/" in l), "")

    s.assert_("a slug that resolves in memory/ is not reported",
              "live-thing" not in citations(out))
    s.assert_("a placeholder that resolves nowhere is not reported",
              "[[link]]" not in out and "(link" not in out)
    s.assert_("it never blocks — a session start with a stranded citation still exits 0",
              rc == 0)

    # A door file and a skill are system too, and one slug in two files is one
    # finding rather than two.
    open(os.path.join(cited, "doors", "text.md"), "w").write("see [[folded-thing]]\n")
    open(os.path.join(cited, ".claude", "skills", "assist", "SKILL.md"), "w").write(
        "reasoning in [[folded-thing]]\n")
    rc, out = ask(started, source="clear", root=cited)
    s.assert_("doors/ and .claude/ are searched as well",
              "doors/text.md" in out and "SKILL.md" in out)
    s.assert_("one slug in three files is reported once",
              out.count("folded-thing (") == 1)

    # A record may cite the archive freely — that is how the archive is found.
    open(os.path.join(cited, "memory", "documents", "an-anchor.md"), "w").write(
        "folded from [[folded-thing]]\n")
    rc, out = ask(started, source="clear", root=cited)
    s.assert_("a record citing an archived record is not a finding",
              "an-anchor.md" not in citations(out))

    # Nothing to report is silence, not a line saying so.
    clean = repo()
    os.makedirs(os.path.join(clean, "archive"))
    open(os.path.join(clean, "CLAUDE.md"), "w").write("no citations here\n")
    rc, out = ask(started, source="clear", root=clean)
    s.assert_("a clean tree says nothing about citations",
              rc == 0 and "point into archive/" not in out)

    # The telemetry directory is data and is never scanned.
    os.makedirs(os.path.join(cited, ".claude", "telemetry", "turns"))
    open(os.path.join(cited, ".claude", "telemetry", "turns", "t.md"), "w").write(
        "[[folded-thing]]\n")
    rc, out = ask(started, source="clear", root=cited)
    s.assert_("telemetry is not scanned",
              "telemetry" not in out)

    # --- broken input must never take the session with it -----------------
    for name, arg in [
        ("a transcript that does not exist", {"transcript_path": "/nonexistent/x.jsonl"}),
        ("no transcript_path at all", {"source": "compact"}),
        ("an empty payload", {}),
    ]:
        r = run([HOOK], arg)
        s.assert_("%s -> exits 0 and still speaks" % name,
                  r.returncode == 0 and "compacted" in (r.stdout or ""))
    r = run([HOOK], "}{not json")
    s.assert_("garbage on stdin -> exits 0", r.returncode == 0)

    d = tempfile.mkdtemp(prefix="antidrift-bad-")
    _dirs.append(d)
    bad = os.path.join(d, "bad.jsonl")
    with open(bad, "w") as f:
        f.write("not json at all\n")
        f.write(json.dumps({"type": "user", "message": {"content": "survived"}}) + "\n")
    rc, out = ask(bad)
    s.assert_("an unparseable line is skipped, the rest still read",
              rc == 0 and "survived" in out)

    n = s.report()
    for d in _dirs:
        shutil.rmtree(d, ignore_errors=True)
    return n


if __name__ == "__main__":
    sys.exit(1 if main() else 0)
