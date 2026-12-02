# Templates

Copy the file, fill the frontmatter, write the body.

Five shapes. `project.md` holds what is true about the world — facts, research,
external reality. `design.md` holds what was chosen and why. `document.md` is
the topic shape, for a subject that has grown its own decisions log.
`area.md` and `contact.md` are anchors.

**The split rule, two triggers, either one sufficient:** the topic accumulates
its own decisions, or **the record stops returning in one read**. Not "it got
long" — the second trigger is a fetch refusing, which is a fact rather than a
feeling.

**Designs and research are transient; anchors remain.** A design folds into
its project's *Designs* section when implemented, and research folds into an
area's or contact's *Standing facts* and *Decisions taken* when settled; the
record then carries `folded-into:` and moves to `archive/`. `kind: reference`
is the one kind that stays until stale. The rule is in `CLAUDE.md`.

**An anchor carries answers, never questions.** `area.md` and `contact.md`
have no present-tense section and no open points: every line is a fact or a
dated decision, and anything unresolved is a line in `memory/tasks.md`, checked
against what is already there so the anchor never becomes a second copy of the
task list. `project.md` is the exception and keeps *Where this stands* and
*Open questions* — a project is the live work itself, not standing knowledge.

**Where no template applies**, the minimum is: Goal → Where this stands → Body
→ Open questions → Decisions log. Only sections with content.

**A record being actively worked adds two things** — `thread: live` in the
frontmatter and a `## Resuming` section holding what is being worked, what is
settled, the one open question, and how the user asked to be worked with on it.
Both come out when the thread closes. Neither belongs on a record nobody is
working. The rule is in `CLAUDE.md`.

**Superseded reasoning is kept in the decisions log, struck through, never in
the body** — the reasoning is evidence even when the conclusion was wrong, but
a body carrying dead options costs more to read than it returns.

They live in `.claude/` rather than in a record tree on purpose: a template is
system, not a record. Under `memory/` every one of them would answer
`rg` queries as a false hit, and the frontmatter check would have to learn about
them. Here, `rg "thing" memory/` stays honest.

`memory/diary/` has no template — a diary file is a date and some prose, and
the design exempts it from frontmatter.
