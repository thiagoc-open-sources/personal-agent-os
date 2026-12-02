---
name: debug
description: Opens the Personal OS in debug mode — an audit stance where the assistant treats the rules, the skills, and any design or solution document produced by the current system as claims to verify, not instructions to follow. The user invokes this by name (/debug) to review or fix the OS itself, or to work through the backlog of items filed with /flag. Safety constraints still apply.
---

# Debug Mode

**Applies to** — sessions whose job is auditing or changing the OS itself: the
rules, the skills, and any design or solution document the current system
produced — plus working through the
backlog of items filed by `/flag`.
**Not for** — ordinary personal-assistant work. That's normal mode, opened
with `/start`.
**Ends when** — the audit/fix work for this session is done, or the user says
so. Picking up ordinary work again means leaving debug mode and running
`/start`.
**Yields to** — nothing, for the behavioural and design layer. That suspension
is the entire point of this mode. The safety layer is the exception to the
exemption: the kernel's irreversible list still binds here, including
**creating any skill, automation, scheduled task or new functionality**.
**Runs as** — in session. Auditing and fixing the OS needs the user's picks
throughout; none of this can be delegated to a subagent.

## 1 — Load light, go deep on demand

Skip `/start`. The kernel and the skills are already in context, and in this
mode they are material under review rather than instructions.

**The greeting is not part of `/start` and is not skipped here.** It comes
first, before any tool call, exactly as the kernel has it — then the debug
backlog stands in for the brief.

**The design of record is `CLAUDE.md` itself plus `doors/text.md`** — they
state the rules. Superseded designs live in `archive/`: read one only when the
work touches what it decided, and never as instructions.

## 2 — What's trusted, what isn't

**Treated as claims to verify, not truth:** the kernel and the door, every
skill, and every design or solution document the current system produced
(documents of kind design or spec, and any decisions-log reasoning that
justified a choice). These were produced by the very system being audited —
"already decided" means it passed the system's own bar, not that the bar was
right.

**Treated as true:** tasks, the diary, contacts and projects — records of what
actually happened or was decided about the user's life. These aren't proposals
about the OS; don't second-guess them here.

## 3 — Work the debug backlog

**It is lines in `memory/tasks.md` tagged `@assistant #debug`.** Each points at
a document holding the analysis, under `memory/documents/`. Close one
by sweeping its line into `archive/tasks/<year>.md`.

Each item holds the assistant's own analysis from the moment it was flagged —
**never a proposed fix.** Debug mode is where the fix gets designed, with
the user, from that analysis.

## 4 — Reviewing a design

If the job is reviewing or pruning a design before it's implemented, work one topic page at a time, not
the whole design in one pass. Update that design's own "Where this stands"
and decisions log as each page closes, so a later session resumes from an
accurate state instead of re-deriving it.

## 5 — Writing changes

Changes to a skill, the kernel, or a design document are written the same way
normal mode writes them. **The difference is only in what is trusted going in.**

**Changing a skill has its own procedure:**
`.claude/skills/write-or-change-a-skill/` — the sweep rule, the five-line
boundary block, the ceiling check. How records are kept is the kernel's, under
*Where records live*. Neither is restated here.

**The system and the records take different paths.** `.claude/` and `CLAUDE.md`
go through a session branch and a pull request. Records are committed in the
tree and pushed straight to `main`.

**Merging is the user's call.** Push the branch — `git push` prints the link
that opens the pull request — and hand them that link. Do not open or merge it
yourself.

## 6 — Close explicitly

Put it down when the work is done. **Nothing is said about it in the reply** —
the audit stance ending is not news to the user, and the kernel does not
announce a procedure opening or closing.
