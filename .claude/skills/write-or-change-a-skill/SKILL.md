---
name: write-or-change-a-skill
description: The procedure for writing a new skill or changing an existing one — including when the user says change the skill, add a rule, or that rule is wrong. Governs how rules are written, never what they say. Read it before editing any skill, this one included.
---

# Write or change a skill

**Applies to** — creating a new skill, or changing an existing one, including
when the user says *change the skill*, *add a rule*, or *that rule is wrong*.
Every skill under `.claude/skills/`, this one included.
**Not for** — writing a project or design record, or building a
deliverable. Those have their own procedures. Not for changing the kernel
either: `CLAUDE.md` is standing behaviour, and this skill governs skills.
**Ends when** — the edited skill, its template and every document downstream of
the change read consistently, and the change is logged.
**Yields to** — the kernel. This skill governs how rules are written, never
what they say. Where it collides with `CLAUDE.md`, the kernel wins.
**Runs as** — in session. It edits the control panel and the sweep needs
judgement.

## The seven procedures

**1. One rule, one place.** Pick the section by the rule's **family** — scope,
vocabulary, structure, process — not by where the problem happened to be
noticed. A rule split across two sections is a rule that gets followed in one
of them.

**2. Replace, never stack.** A new rule that contradicts an existing one
**replaces** it. Two rules covering the same ground is how the old rules page
broke.

**3. One word, one meaning per skill.** Before adding a rule, check whether a
term already there is being used in a second sense. **Rename rather than
reconcile.** A rule that appears to conflict with another is more often
ambiguous vocabulary than a real conflict — rule out the ambiguity before
rewriting anything.

**4. Sweep downstream — templates first.** A changed rule invalidates work
already produced under the old one. Find those documents and fix them in the
same turn. Start with the skill's own template: a skill with a template holds
its rules in two places, and an unswept template quietly reintroduces what was
just removed. This is the step that gets skipped, and it is usually the reason
the rule was worth changing at all.

**5. Declare the boundary.** Every skill opens with five lines — **Applies to /
Not for / Ends when / Yields to / Runs as** — and a skill without an *Ends
when* is not finished being written. A procedure with no stated end never gets
put down: it stays in force through unrelated work and blends with whatever
loads next. *Yields to* is the other half: a skill states what outranks it, so
a collision resolves by rank instead of by whichever file was read last.

**Runs as** is *in session* or *delegated*, and it is decided by
**decision-dependence, not by how mechanical the work is**. Delegate a defined
output that needs nothing from the user mid-run; keep anything gated on their
picks, because a subagent cannot ask them a question and cannot be corrected
halfway. Delegating on *action vs reasoning* instead sends the short skills
away and leaves the heavy ones resident — the opposite of the intent. A
delegated skill must also be **self-contained**: it names the records and paths
the subagent has to read, since nothing is inherited, and it specifies a
returned result rather than a conversation.

**6. Log the change and the reasoning.** One line in the relevant decisions
log: what changed, what it replaced, and why. Without the why, a later
clean-up pass deletes it as redundant.

**7. Ceiling check.** Seven procedures is near the limit of what actually gets
followed; twelve is not followed at all. If a skill is at its ceiling and
something new is genuinely needed, **name what comes out** rather than adding
to the pile.

## What does not belong in a skill

Project-specific facts, one-off decisions, anything specific to one engagement
or place. The filter: **a procedure earns its place only if it repeated AND
changed an outcome.** Everything else belongs in the project record.

**And the load-bearing test: anything that must still be true after the skill
closes does not belong in a skill.** Standing behaviour — how to reply, how to
decide, how records are kept — belongs in the kernel. This is the test that
makes closure possible at all. A skill carrying standing behaviour cannot
safely be put down, so it never is, and the pile of always-on rules grows back.

## Editing this skill

Rules 2, 3 and 7 apply here too.

## Decisions log

Keep the log for a skill as one line per change (see procedure 6), in the skill
that changed.
