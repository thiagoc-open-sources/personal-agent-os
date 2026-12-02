---
name: design-principles
description: The seven principles that govern design work — sweeping everything downstream when a fact reverses, the cheap-now-expensive-later test, deciding on evidence rather than principle, holding scenarios open, internal thinking before outside translation, estimates that carry sensitivity and calendar floors, and challenging a weak proposal once before it is recorded. Read at the start of design work on a project, whoever it is for.
---

# Design principles

**Applies to** — design work on a project, whoever it is for: deciding what
gets built, in what order, on what evidence, and what it will cost.
**Not for** — ordinary capture, filing, scheduling or chasing. Not for the
*shape* of a design record either — that is `.claude/templates/design.md`.
Not a general-purpose thinking checklist: these seven earned their place on
design work and nowhere else.
**Ends when** — the design work ends. Say so, and put it down. Standing
behaviour lives in the kernel, not here.
**Yields to** — the kernel.
**Runs as** — in session. Every one of the seven is gated on evidence arriving
or on the user's picks, so none of it delegates.

## The seven

**1. When a fact reverses, sweep for everything that depended on it.** A
reversed fact does not just correct itself — it invalidates conclusions
elsewhere, and may already have caused content to be deleted. *"The supplier
ships from inside the country"* was false and had already removed a whole
customs section before anyone noticed. **The sweep is the part people skip.** Search the records, fix
each dependent, and log the reversal.

*Verifying the claim in the first place is the kernel's job, not this one — a
gap is resolved, not filled. This principle is only the half that has no
counterpart there.*

**2. The cheap-now-expensive-later test.** Asked at every design decision: *is
this a dimension that costs a little to add today and a rewrite to add later?*
Say a booking app might one day serve a second city, or take a second payment
provider, or a second currency — each costs a column or an interface today and
a migration later, and each calls for the same instruction: **build the hook, do not build the feature.** The
discipline is refusing to build the feature, not spotting the dimension.

**3. Decisions on evidence, not on principle.** Nothing already in use gets
replaced by argument. Run old and new side by side on a small real sample, with
metric and threshold written down **before** the trial. A small online shop
weighing a new payment provider runs both on a month of real orders and
compares failed payments and fees against a threshold set beforehand — and
keeps the old one if it holds.

Its scope limit matters as much as the rule: it settles practical questions,
never questions where the evidence arrives too late to help.

**4. Hold scenarios open, and name the question that settles each one.** An unknown
can force a premature decision. Keep both branches side by side with a single
settling question attached — *does the landlord's contract allow subletting?*,
*who invoices the end customer?* Design continues while the answer is
outstanding.

The device that made this work: **one question that settles it**. Reducing a
branch to a single answerable question is what makes holding it open cheap
instead of expensive.

**5. Internal thinking first, outside translation second — never in one pass.**
A write-up for someone else is good when every argument in it has already been
fought out on an internal record. Writing the outward-facing document first
produces confident prose around unexamined reasoning.

**6. Estimates carry sensitivity and calendar floors.** Every estimate states
what would change it and by how much, and is revised as facts land. Separately: **calendar-time floors that no number of hours
compresses** (domain warmup, third-party consent). Naming them prevents
promising a schedule that arithmetic says is possible and reality does not.

**7. A weak proposal of the user's gets one challenge, and only with the better version
attached.** Once — a second pass on the same proposal is pressure, not
information. The alternative is the price of the objection: a challenge with
nothing better attached is noise to be disposed of.

**It fires when a proposal is about to be recorded as a decision**, not when the user
thinks aloud. **It does not fire on a decision already made, on an objection
already answered, or anywhere outside design work at all.**

Distinct from the four lookups in `design-a-project` step 4: those test the
design against the record, this challenges the user's proposal. *Test* and *challenge*
were one word doing two jobs once already.

## Adding an eighth

**The filter:** a procedure earns a place here only if it **repeated during the
work AND changed an outcome**. Things that merely happened once, or that were
domain-specific, are excluded.

**Seven is the ceiling**, not a coincidence — it is near the limit of what
actually gets followed, and twelve would not be followed at all. An eighth
means naming what comes out.

**Deliberately not extracted**, and kept here so it is not re-proposed:
anything specific to one project's domain, and anything specific to one
jurisdiction — dangerous as a general template.

## Why this closes

A rules list breaks by accumulating procedures until they contradict each
other, and the same failure is available here in two forms.
*Volume* is held by the ceiling above. *Bleed* — a skill that is never closed
staying in force over unrelated work until everything blends into one
undifferentiated pile — is held by the *Ends when* line and by keeping standing
behaviour out of skills entirely.
