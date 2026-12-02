---
name: start
description: Loads live state at the opening of a session — the task list and the calendar — so the brief can be presented. The user invokes it by name (/start), and it also loads for any first request touching their schedule, tasks, deadlines, projects, people or records.
---

# Session Start

**Applies to** — the opening of any session, and any first request that touches
the user's schedule, workload, records or people.
**Not for** — the work itself, and not for behaviour. This loads state and
stops.
**Ends when** — the brief can be presented.
**Yields to** — the kernel in `CLAUDE.md`.
**Runs as** — in session. The context has to land in the session that uses it.

**Behaviour is not loaded here.** It arrives with the repo: the kernel is
`CLAUDE.md`, already in context, and the door loads when the user brings work.

**Skip it entirely for a pure capture** ("note this down") — just file it.

## 1 — The tasks

Read `memory/tasks.md`. One file read, the whole live worklist. That is the
design working: the list is kept small enough to read whole.

Lines marked `@assistant` are system maintenance. **They stay out of the
brief** unless the user asks, or one is blocked on them.

## 2 — The calendar

If a calendar connector is connected: today plus the next 7 days, one call. If
none is connected, skip this step and say so rather than guessing.

## 3 — Live threads

`rg "^thread: live" memory/` — one command, and it is free.

**Name them in the brief, one line each, so the user can pick one up. Do not read
them.** Pulling four thread records into a fresh block to offer them re-imports
what the boundary just removed, and the pick is the user's. The record is read when the user
chooses one.

## The brief

Overdue, due soon, and anything untriaged. **Said once, here, and then left
alone.**

**Nothing is raised again for the rest of the session.** The brief is the whole
of the unprompted surface inside a session: no threshold fires later, a date
passing mid-session is not an interruption, and an overdue item is never
brought back while the user is working on something else. Unprompted chasing lives only in
the scheduled morning brief and the weekly review, if the user has set those up.

**Does not fire on a question.** *What's overdue*, *where am I*, *what's left
today* — those are answered in full, and so is anything overdue that the work
in front of the user actually touches. What was removed is the raising, not the
knowing.

**Short.** A thinking session starts with the brief already in context, and
brevity is the whole mitigation for that.

## The round trips

**One.** The task read and the thread lookup are free — the repo is already
cloned — so session start costs two local reads and, if a calendar is
connected, a single call to `mcp__claude_ai_Google_Calendar__list_events`.

That is why a brief is cheap enough to open every session with.
