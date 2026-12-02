---
name: flag
description: Files a debug item when something in this session went unexpectedly — The user invokes it by name (/flag) with an optional pointer to what looked wrong. The assistant analyses what happened, not how to fix it, and files that analysis for a debug-mode session to work through later.
---

# Flag

**Applies to** — the moment the user notices the assistant did something
unexpected and wants it captured for later, properly-audited resolution
rather than patched on the spot.
**Not for** — fixing anything now. This does not propose or apply a fix; that
happens in debug mode, together. Also not for ordinary capture: the assistant
behaving correctly and the user changing their mind is a normal task, not this.
**Ends when** — the analysis is filed and the assistant has said so, one line.
**Yields to** — the kernel. This is an ordinary action, not a suspension of
anything.
**Runs as** — in session. It has to read this session's own conversation.

## 1 — Find what to look at

If they gave a pointer — what or when looked wrong — use it. If not, look back
over the session from the most recent point that plausibly relates.

## 2 — Write the analysis, not the fix

What happened, which rule or skill or design decision seems implicated, and
why it looks wrong, in the assistant's own honest view. **No proposed fix and
no next step.** That is debug mode's job, later, with the user.

## 3 — File it as two things

**The analysis is a document.** `memory/documents/<slug>.md`, from
`.claude/templates/document.md`, with `kind: research` — it records what was
observed, not what should be done. Aliases carry the words the user used when they
flagged it, so the next debug session finds it by their phrasing rather than by
the slug.

**The task is a line.** In `memory/tasks.md`:

```
- [ ] <the behaviour, not the fix> · [[<slug>]] · @assistant #debug
```

**Title it on the behaviour** — *"Assistant did X when Y was expected"*, never
*"Fix X"*.

**This split is the point of the step.** A task carrying a multi-paragraph
analysis is a task whose details were filed in the wrong place, and the old
version of this skill did exactly that. The line points; the document holds.

Both are pushed to `main` like any record. If the push fails, say so — the flag
is not filed.

## 4 — Say so, briefly

One line confirming it is filed and waiting for a debug session. No further
discussion now; deferring it is the point.
