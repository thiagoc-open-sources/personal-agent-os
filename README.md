# Personal OS

Hi there 👋

This is a small operating system for your life, built on Claude Code. It's just
a Git repository full of plain Markdown, plus a few hooks and skills, that turns
Claude into an assistant who **remembers what you committed to, keeps your
records tidy, and helps you think a problem through**, so you don't have to hold
all your open loops in your head.

It's built around one idea: **the repository is the system.** Everything the
assistant knows is a file you can read, search and `git log`. If your laptop
dies, you lose a laptop, not a memory.

## The problem

Chat assistants forget. You explain your situation on Monday and re-explain it
on Friday. Notes apps remember, but nobody files into them at 11pm when
something comes up. And the more an assistant "remembers" inside a long chat,
the worse it gets: the context fills up, details blur, and you can't tell what
it's actually relying on.

## What it does

- **Captures as things come up.** Say "I'll send that on Thursday" and it
  becomes a task. Say how you slept and it goes in your diary, in your own
  words. Mention a person and they get a contact record. No questions asked,
  nothing batched for the end of the day.
- **Keeps everything findable.** Records are small Markdown files with a bit of
  frontmatter (`aliases`, `updated`) so a plain `rg` finds them by the words you
  actually use. A check refuses to commit a record that couldn't be found again.
- **Carries long work across sessions.** Anything that outlives one reply
  (a design, a learning plan, a multi-step project) is a *live thread* with a
  short "Resuming" note. Close the laptop mid-thought, come back next week, and
  the assistant picks up from that note instead of re-reading everything.
- **Thinks with you.** `/assist` is the one door for filing, planning and
  working through a decision. A few skills (design a project, review or prune a
  design, teach me something, audit the OS itself) give that thinking a shape.
- **Commits for you.** At the end of every turn a hook runs the check, commits
  what changed and pushes it to `main`. You never run a "save" step.

## How it's put together

```
CLAUDE.md      the kernel: the rules the assistant always follows
doors/         the file a session receives at start (greeting, reply style)
.claude/       skills, three assistants, hooks, checks, record templates
memory/        your records: profile, tasks, diary, projects, documents
archive/       finished or superseded records, kept for "why did we..."
```

**The kernel** (`CLAUDE.md`) is short on purpose. It says what gets captured and
when, where each kind of record lives, how long-running work is handled, what
needs your confirmation first, and when to stay quiet.

**Three assistants**, split so a web page can never tamper with your records:

- `retrieval` reads across your own files and cannot touch the internet.
- `researcher` reaches the web and cannot open a file.
- `executor` does a defined job that needs no decisions from you mid-run.

## What's enforced, and what's only advice

I like to be straight about this, because a rule that calls itself hard but has
nothing that can refuse is just a suggestion with a loud voice.

**Enforced by hooks and settings:**

- A **session-start hook** gives the assistant the local time and its door file.
  If you don't see the local-time line at the start of a session, `settings.json`
  was rejected and *every guard below is off*. The assistant is told to say so.
- A **web door**: only the `researcher` assistant can fetch web pages.
- A **write lease**: a background assistant that has been handed some files
  blocks everyone else (the main session included) from writing to them.
- A **stop hook** runs the record check, then commits and pushes `memory/` and
  `archive/` to `main`. A record that couldn't be found again is never committed.
- An **anti-drift hook** re-orients a session after a compaction or `/clear`:
  what branch you're on, what's uncommitted, what you actually asked for.
- `AskUserQuestion` is denied, plus a few obviously destructive shell commands,
  and edits to the assistant's own guard config.

**Advice, written down in the kernel:** how to word captures, when to ask you a
question, what needs a yes before it runs (sending messages, spending money,
deleting, anything that keeps a record somewhere else), and how to behave when a
tool refuses. Nothing intercepts those. They're instructions Claude follows.

## Getting started

You need **Claude Code**, **Git**, and a shell with **bash, python3, jq, GNU
date and `timeout`**. Linux, macOS (install GNU coreutils) and WSL are the
smooth paths. On Windows, use WSL or Git Bash: the hook test suite doesn't run
natively on Windows.

1. **Use this template** (or clone it) and push it to a **private** repository.
   It's where your life goes, so keep it private. The stop hook pushes to
   `main`, so the assistant needs push access there.
2. **Fill in `memory/profile.md`**: your name, the language you want answers in
   and your timezone. The assistant greets you by that name.
3. **Optional: set your timezone for the hooks** with an environment variable,
   for example `export PERSONAL_OS_TZ=Europe/London`. Otherwise the system
   timezone is used.
4. **Open Claude Code in the repo** and start talking. You should see a
   local-time line at the start of the session. That's your proof the guards
   are on.
5. Type `/start` any time to load your tasks and open threads, and `/close` when
   you're wrapping up.

To check the hooks yourself (this is the one test script worth running once):

```bash
bash .claude/checks/hooks-refuse.sh
```

### Optional extras

- **A calendar.** If you connect a calendar connector, the assistant files
  dated tasks there too, after checking the day first so it never double-books.
  Without one, that part just stays off.
- **A nightly diary routine.** A scheduled routine can assemble "what the day
  contained" from your commits. Without one, that half of the diary stays blank
  (the "how I felt" half is always your own words).

## Make it yours

Everything is a file you can change. The kernel, the skills and the hooks all
live in the repo, and the system's own files go through a pull request rather
than straight to `main`, so you can review any change to how the assistant
behaves before it takes effect. `/debug` opens an audit mode for fixing the OS
itself, and `/flag` records "that looked wrong" for later.

## A note on how it grew

This started as one person's private system and was cleaned up into a template.
The rules in the kernel are the ones that survived real use, and the hooks exist
because advice alone kept getting ignored. It's a work in progress. If
something here is confusing, wrong, or just annoying, open an issue. I'd rather
know.

## License

Apache-2.0. See [LICENSE](LICENSE).
