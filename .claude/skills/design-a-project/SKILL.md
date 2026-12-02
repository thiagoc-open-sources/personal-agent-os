---
name: design-a-project
description: Starting or continuing design work on a project — scoping a problem, choosing an approach, working out an architecture, estimating effort. Opened by let's design, what are the options, how should we build this, or picking up a project that already has a design record.
---

# Design a project

**Applies to** — starting or continuing design work on a project: scoping a
problem, choosing an approach, working out an architecture, estimating effort.
Also *let's design*, *what are the options*, *how should we build this*, or
picking up a project that already has a design record.
**Not for** — implementation, coding, or writing a deliverable for the person
the design is for.
**Ends when** — the session's design work stops: what was decided is in the
record and the conversation has moved to something else. A single pick does not
close it — a design session makes many.
**Yields to** — the kernel.
**Runs as** — in session. Every step is gated on the user's picks.

The seven principles this rests on are in `design-principles`, and are not
restated here.

## Non-negotiables

**1. Design before implementation — and deep enough to run it.** Do not write
code or propose an implementation until the design record has a picked
structure. If the user asks for code first, note the design gap in one line, then do
as asked. **A design is finished not when the decisions are made, but when
the first irreversible step can be executed from it** — exact names, fields and
values, at that depth and no further. Reversible steps are discovered by doing;
irreversible ones cannot be.

**2. Every design decision lands in a record in the same turn.** The chat
carries the conclusion; the record carries the reasoning.

**3. Superseded reasoning is kept — in the decisions log, not in the body.**
Never silently deleted: the reasoning is evidence even when the conclusion was
wrong. But the body carries only what is true now, so that reading the record is
not reading a debate. Struck-through text left inline is what makes a design
record cost more to read than it returns. Everywhere else in the OS, the section
is simply rewritten.

## Record structure to create

Copy the templates in `.claude/templates/` rather than writing shapes from
scratch. **The template is the shape.**

- **`project.md`** — what is true about the world. Facts, research, external
  reality.
- **`design.md`** — what we chose and why. Options, trade-offs, decisions,
  estimates.
- **`document.md`** — the topic shape. Split one off when a subject accumulates
  its own decisions.

Every design record opens with **Where this stands** — about five lines: what
is decided, what is being decided now, what is blocked and on whom. It is
rewritten by the same edit that changes the design, and it is the only section a
returning session has to read before it can work.

**Two triggers for splitting, either one sufficient.** The subject grows its own
decisions log — or **the record stops returning in one read**. Not when it feels
long: when a read has to be chunked, the record has already failed at being
read. Split by subject, leave a one-line pointer for each, and keep *Where this
stands* on the parent.

## The flow

**1. Tag provenance before anything else.** For every fact about how things
currently work, record where it came from and how reliable it is. A
person describing their own process from memory gives strong leads, not
confirmed configuration. Put that warning in the record. Facts that later
reverse almost always came from an untagged source.

**An uncited inference is an open question, never a fact.** A claim not read in
a source or confirmed by the user goes to *Open questions* as a question. It does not
go into the body as a statement, where nothing distinguishes it from something
verified.

**2. Verify what can be verified.** Run the lookup, read the vendor's own
documentation, check the live page. Do not assert what can be checked in two
minutes.

**3. Interview with trade-offs, when the user asks for one.** Ask in plain prose, in
the reply — the kernel owns why, under *Asking*. **Every option carries its
objective cost as well as its benefit, including for the option being
recommended.** Then record the answers as settled axes so later work does not
reopen them.

**4. Produce the candidate structures the work actually found — two or three
where they exist, one with a stated reason where it does not — then test the
pick and cut it to a first delivery.** Hold the settled axes constant; let the
structures differ on scope and commercial shape. Each gets: what it delivers,
what it costs, what argues against it. Then pick one, with the reason — and the
one line that would make it wrong.

**Never manufacture an alternative to fill the count.** One written to be
rejected makes the pick look tested when nothing tested it, and a later session
cannot tell a real fork from a decorated one. **Where the work found a single
approach, say so and say why** — that sentence is the evidence the space was
searched, and it is what the second candidate was standing in for.

**The pick is the final product.** It is not what gets built first, and it is
not what gets sold first. Cut it in two:

- **v1 is the stated problem of the person you are designing for, solved
  reliably and efficiently.** Their words, their chain, taken from the project
  record before any of our reframing. Everything else — including our best findings — becomes a numbered
  refinement wave, delivered after v1 in order, until the design is reached.
- **Derive v1 from what they asked for, never from what we found.** Our findings
  are usually sharper than their plan, and that is exactly the trap: a v1
  anchored on our own reframe delivers something they never asked for and
  cannot recognise as their problem being solved. Their plan is the
  specification for v1; our findings are the waves.
- **A refinement enters v1 only if v1 is worth materially less without it.**
  That is the entire test, and it is deliberately strict — *good*, *cheap* and
  *while we are in there* are not reasons. Cheap-now-expensive-later hooks are
  the standing exception, because they cost hours now and a rewrite later; they
  enter v1 invisibly and are not described as features.
- **Each wave is deliverable on its own and leaves a working system behind it.**
  A wave that only makes sense with the next one is not a wave, it is a phase of
  the same delivery.
- **State what v1 cannot do, at the same time as what it does.** A first
  delivery with an unstated gap is a promise nobody made.
- **Some of what they asked for may be undeliverable as stated** — by
  permissions, by law, by a third party. That does not move it to a later wave.
  It stays in v1, delivered up to the line, with the line named and the reason
  given.

This cut is what any later write-up is built from, so it happens in the design
record and not in the write-up. A design that has not been cut this way cannot
produce an honest one, because everything in it reads as included.

**The test is against the record, never against intuition** — self-critique from
the context that produced the answer is the weakest check available. Four
lookups, each answerable from what is written down:

- Does it contradict a settled axis?
- Does it rest on a fact tagged second-hand or unverified?
- Does it rest on an unverified claim about what is possible? **Verify negative
  claims harder than positive ones** — a wrong *we cannot* deletes an option and
  leaves no trace, while a wrong *we can* surfaces at build time. Feasibility is
  not scope: that something is not already in the design is never an argument
  against adding it.
- Does it create a second home for a fact that already has one?

Technical work only. **It never reports itself** — no "I stress-tested this": it
either changes the pick or it emits the one line of residual risk, and if the
lookups find nothing it writes nothing. Before an irreversible step the same
test runs delegated, because an independent reader sees what the session that
wrote the records cannot.

**5. Apply the cheap-now-expensive-later test at every decision.** Is this a
dimension that costs a little to add today and a rewrite to add later? When yes
— **build the hook, do not build the feature.** Refusing to build the feature is
the hard part.

**6. Never propose replacing something already in use on argument alone.** Run
old and new side by side on a small real sample, with metric and threshold
written down **before** the trial. This settles practical questions only, never
ones where the evidence arrives too late to help.

**7. Hold unknowns open, and name the one question that settles each.** Keep
both branches side by side with a single answerable question attached. Design
continues while the answer is outstanding. Reducing a branch to one question is
what makes holding it open cheap.

**When the unknown is what the person you are designing for can obtain,
decide, or ask of someone else, inference never settles it.** What they can get
from their own IT, their manager, their lawyer or their budget is theirs to know and ours to ask about.
Do not write the design as though the answer is no.

**Write the requirement, not the verdict.** State what it would take to reach
the outcome, in terms they can act on, and let them decide whether to pursue it.
*If you want X, here is what it needs from you* — never *X is not available to
you*.

The design still does not wait: it proceeds on the branch that needs nothing
from them, and the other stays in the record as something they can pick up.
**Independence from an answer is a property of the design, never a statement
about their reach.** Those two are one restatement apart, and it is the
restatement that goes wrong.

**8. Estimate with sensitivity and calendar floors.** Break down by wave, v1
first and separately, so the first delivery carries its own number and is not
read out of a total. Convert to weeks at several weekly commitments, and state
what would change the number and by how much. Separately name **calendar-time
floors that no number of hours compresses** — warmup periods, third-party
approvals, external reviews.

## When a fact reverses

**This is the highest-value habit in the method.** When something turns out to
be wrong, sweep for everything downstream that depended on it. A reversed fact
does not just correct itself — it invalidates conclusions elsewhere, and may
have already caused content to be deleted. Search the records, fix each
dependent, and log the reversal.

## Editing this skill

Follows `write-or-change-a-skill`.
