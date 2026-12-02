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

**And the half of the diary that is the user's.** If they said anything this session
about how they were — how they slept, how something felt, how it landed — and it is
not already in `memory/diary/<today>.md`, put it there in their words. Create the
file if it does not exist. **Only that half**, and only if they actually said it:
nothing here is inferred, and nothing is asked.

**This is a backstop, and a leaky one by construction.** Capture should already
have happened while the session ran, and a session that is abandoned never
reaches here at all. That is precisely why capture is live and this is not the
mechanism.

## The diary is not written here

What the day *contained* is assembled overnight from the day's own commits by a
scheduled routine, if the user has set one up; otherwise that half stays blank.
Either way it does not depend on a session being closed.

**What that leaves here is the one thing a routine cannot produce:** how the
user was. No commit records it, so if they said it and it was missed, section 1
is where it gets caught.

**With a routine set up, the entry for today lands the next morning, not
tonight.** If the user asks for the day's entry during the session, say that
rather than writing one — a second account of the same day is a duplicate.
