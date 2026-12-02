---
name: close
description: Closes out a session — files anything discussed but never captured, and audits dated tasks against the calendar. The user invokes it by name (/close) before ending a session. Also offer it when they signal they are wrapping up ("that's all", "done for today", "see you tomorrow"). Nothing in it waits on them.
---

# Session Close-Out

**Applies to** — the end of a working session: filing what slipped.
**Not for** — capture itself, which happens live as things come up. This
catches what did not.
**Ends when** — the sweep has run.
**Yields to** — the kernel in `CLAUDE.md`.
**Runs as** — in session, and **nothing in it waits on the user.** They type
`/close` and are done. Anything they want to add, they add afterwards.

**Nothing here is a question.** Everything is acted on and reported, subject to
the kernel's irreversible list. Where a gap genuinely needs the user's decision, it
becomes a task line tagged `#inbox` and one line in the reply — the close is
never held open for an answer.

If everything is already in order, say so in one line and stop. **Do not
manufacture findings.**

**It does not check that anything was pushed.** The Stop hook does that on
every turn, this one included.

## 1 — Sweep for what was never filed

Re-read the session from the start, and file anything mentioned but absent
from the records and the calendar. The kernel's trigger table decides what fires;
anything too thin to act on becomes a task line tagged `#inbox`.

**Then the calendar, both directions** (only if a calendar connector is connected). Every line in `memory/tasks.md` carrying
a `due` date gets an event — an appointment becomes an event, a dated deadline
gets a reminder — **subject to the kernel's look-first rule, which is what
decides whether one is already there.** This sweep is where duplicates come
from: it runs against the task list, and the task list does not know what is on
the calendar. Every event created this session with no task line pointing at it
gets the link. Both are bookkeeping, not decisions.

**This is a backstop, and a leaky one by construction.** Capture should already
have happened while the session ran, and a session that is abandoned never
reaches here at all. That is precisely why capture is live and this is not the
mechanism.
