# Personal OS

Hi there 👋

## Why I built this

When software engineers start working with AI, they usually have to figure out
three things on their own: how to organise their projects, how to build agents
for specific tasks, and how to keep their data safe with these new tools. I went
through that myself, and Personal OS is what came out of it.

It's meant as a canvas. You can use it to learn how agents actually work (how
they remember, how work gets split between them, where the guard rails sit), and
then start customising it into your own personal assistant. One that organises
your personal projects, work included, and can also write code and manage your
codebases. In my experience, that last part is something chat-style workspaces
such as Claude Cowork don't handle well.

It started as my own private system and was cleaned up into a template

## What it is

Personal OS is a Git repository of plain Markdown files, plus a few skills, hooks
and helper assistants, built on Claude Code. (I say "assistants" from here on;
most tools call them agents.)

You talk to one assistant. It files what you decide, keeps your tasks and
projects straight, and thinks problems through with you. Behind it, other
assistants read your records, research the web or do bulk jobs, each locked into
only the access it needs. Your project knowledge lives in files you can read, and
every long task leaves a handoff note, so a fresh session can pick up exactly
where you stopped.

> ### Built for personal projects, not for personal data
>
> This OS is designed to **organise personal projects and development**, with work
> as one example: designs, decisions, tasks, research and the people involved in
> them. It is **not** meant to hold personal data.
>
> The assistant is a cloud model. Whenever it reads one of your records, that
> content travels to the model provider's servers as part of the conversation,
> and so does anything you type. Treat it like any other cloud AI tool:
>
> - Keep to project and development material.
> - Don't store passwords, API keys, health, financial or identity details.
> - Don't put in anything your employer or clients don't allow you to share with
>   an AI service. Check your provider's data terms and your employer's policy.

## The idea in three pillars

1. **Memory lives in files.** Everything the assistant knows is a
   small Markdown file in your repository. You can read it, search it, diff it and
   `git log` it. If your laptop dies, you lose a laptop,
   not your project knowledge.
2. **Work is split across assistants.** One assistant talks to you and writes
   your records. Others read, research or run long jobs in the background, and
   report back only what you need.
3. **Context is treated as a budget.** The whole system is designed around the
   fact that a conversation can only hold so much, and that it can end or be
   compacted without warning.

## How it deals with context

A long conversation with an assistant tends to blur: details fall out of the
window and old decisions get quietly contradicted. These are the ideas behind
how this OS keeps that from happening. None of them is complicated, but together
they're why a long working relationship with the assistant doesn't degrade.

- **Handoffs are written as you go.** Anything that outlives one
  reply (a design, a migration, a learning plan) is a *live thread*. It keeps a
  short "Resuming" note with four things: what's being worked, what's settled,
  the one open question, and how you like to work on this. The note is rewritten
  whenever the work moves, because a session can end or be compacted without
  warning, so the handoff can't wait for a tidy ending. A fresh session reads that
  note and nothing else.
- **`/clear` is the way.** Compaction is expensive and
  lossy. Starting fresh is cheap here, because the state lives in your records.
  The one thing an empty context can't know is the state of the repository, so I've
  created a start-up hook for this that reports: which branch you're on, what's uncommitted,
  what hasn't been pushed. If a compaction does happen, another hook restates what
  the session was for and what you actually asked.
- **No index, no database.** Records carry the words *you* use for them (their
  aliases), and a plain text search finds them. When a search misses a record
  that exists, the missed word is added to that record, so the lookup improves
  with use.
- **Working documents are temporary.** When a design is built or a piece of
  research has done its job, it *folds*: its decisions, each with a one-line
  reason, move onto the project's permanent record, and the working document goes
  to `archive/`. What you're working on stays small, and the *why* stays
  searchable.
- **Records are organised by subject.** A new fact rewrites its
  entry instead of adding a line to a growing log, and a claim that turned out
  false is deleted. A record that can only grow is how
  context rots.
- **Replies carry one open thing at a time.** The assistant puts your next action
  in the reply, and anything else goes in a record.

**Note:** I designed this reply system because I realised that LLMs, after many
iterations when the context grows, tend to throw a lot of compressed information
and all sorts of questions at you in a single reply. After a certain amount of
context, it's hard for an LLM to keep the information digestible. Designing a
project with an assistant that throws three or four questions on different
subjects at you in every reply can be really exhausting. With this reply system,
the assistant shows you the information and its questions one at a time, in a
structured manner.

## The cast: how the assistants work together

```mermaid
flowchart LR
  You([You]) --> Main["Main assistant<br/>talks to you, writes your records"]
  Main --> R["retrieval<br/>reads your files, no internet"]
  Main --> W["researcher<br/>reaches the web, can't open a file"]
  Main --> E["executor<br/>bulk jobs, can run in the background"]
```

- **The main assistant** is the only one that talks to you and the only one that
  decides what gets filed. It does the work that depends on your words and your
  picks.
- **`retrieval`** reads across many of your own records and returns findings. It
  has no web access.
- **`researcher`** reaches the web and returns findings. It can't open any of your
  files.
- **`executor`** carries out a defined job that needs no decisions from you
  mid-run, such as renaming across twenty records, sweeping aliases or archiving.

A few rules make this work well:

- **The split is a security boundary.** A web page is untrusted text. If the
  assistant that reads pages could also open your files, a poisoned page could
  reach everything. So the one that reads the web can't read your records, and
  the one that reads your records can't reach the web. A job that needs both is
  two jobs, joined by the main assistant.
- **Only findings come back.** A helper returns a short result instead of its
  whole working, so your main conversation stays lean.
- **Just delegate it, man.** Long reads, research and mechanical
  sweeps go out to a sub-assistant. Captures, lookups and anything drawn from your own words stay in
  the main session, because that's where fidelity matters.
- **Background writers take a lease.** Before an assistant starts writing in the
  background, it claims the exact files it owns, and nothing else may write them,
  the main session included. That stops two writers silently overwriting each
  other.

## A day with it

1. You type anything. A hello is enough: it greets you and takes whatever work
   you bring. Your tasks and open threads are read when you ask or when the work
   needs them. If you want the overview up front, `/start` loads it on demand.
2. Mid-conversation you say "I'll review the auth PR on Thursday". It becomes a
   task line, with no question asked. If you give a day and a time and have
   connected a calendar, it checks the day first so it doesn't create a duplicate.
3. You spend three sessions designing a migration. Each time the thread's
   "Resuming" note is rewritten as things get decided, and you pick the thread up
   from that note, not from a pile of old chat.
4. You `/clear` between pieces of work. It costs you nothing, because the next
   session starts from the repository state and the records.
5. You ask for a sweep across forty records. `retrieval` reads them and reports,
   and your main conversation only receives the findings.
6. At the end of every turn a hook checks that every record can be found again,
   commits what changed and pushes it to `main`. There's no save step.
7. When the migration ships, the design folds into the project's permanent
   record and moves to the archive.

## What's enforced, and what's only "advice" (prose commands)

**Enforced by hooks and settings:**

- A **session-start hook** gives the assistant the local time and its door file.
  If you don't see the local-time line at the start of a session, `settings.json`
  was rejected and *every guard below is off*. The assistant is told to say so.
- A **web door**: only the `researcher` assistant can fetch web pages.
- A **write lease**: a background assistant that has been handed some files
  blocks everyone else from writing them.
- A **stop hook** runs the record check, then commits and pushes `memory/` and
  `archive/` to `main`. A record that couldn't be found again is never committed.
- An **anti-drift hook** re-orients a session after a compaction or `/clear`.
- `AskUserQuestion` is denied, plus a few clearly destructive shell commands and
  edits to the assistant's own guard config.

**Advice, written down in the kernel:** how to word captures, when to ask you a
question, what needs a yes before it runs (deleting a record, sending anything to
another person, overwriting something that can't be recovered), and how to
behave when a tool refuses. Nothing intercepts those. They're instructions Claude follows.

## What's in the repository

```
CLAUDE.md      the kernel: the rules the assistant always follows
doors/         the file a session receives at start (greeting, reply style)
.claude/       skills, the three assistants, hooks, checks, record templates
memory/        your records: profile, tasks, projects, documents
archive/       finished or superseded records, kept for "why did we..."
```

**The kernel** (`CLAUDE.md`) is short on purpose. It says what gets captured and
when, where each kind of record lives, how long-running work is handled, what
needs your confirmation first, and when to stay quiet.

**Skills** give common kinds of thinking a shape: `/assist` is the one door for
filing, planning and working through a decision. `/start` and `/close` are both
optional: `/start` loads your tasks and open threads on demand, and `/close` is
a final check, when you wrap up, that everything got filed. Capture happens as
you go, so neither is required. There are also skills for designing a project, reviewing or
pruning a design, learning a subject, auditing the OS itself (`/debug`) and
flagging something that looked wrong (`/flag`).

## Getting started

You need **Claude Code**, **Git**, and a shell with **bash, python3, jq, GNU
date and `timeout`**. Linux, macOS (install GNU coreutils) and WSL are the
smooth paths. On Windows, use WSL or Git Bash: the hook test suite doesn't run
natively on Windows.

1. **Use this template** (or clone it) and push it to a **private** repository.
   The stop hook pushes to `main`, so the assistant needs push access there.
2. **Fill in `memory/profile.md`**: your name, the language you want answers in
   and your timezone. The assistant greets you by that name.
3. **Optional: set your timezone for the hooks** with an environment variable,
   for example `export PERSONAL_OS_TZ=Europe/London`. Otherwise the system
   timezone is used.
4. **Open Claude Code in the repo** and start talking. You should see a
   local-time line at the start of the session. That's your proof the guards
   are on.
5. Optional: type `/start` any time to load your tasks and open threads, and
   `/close` when you're wrapping up. Neither is required, because the assistant
   captures things as you go.

To check the hooks yourself (the one test script worth running once):

```bash
bash .claude/checks/hooks-refuse.sh
```

### Optional extras

- **A calendar.** If you connect a calendar connector, the assistant files
  dated tasks there too, after checking the day first to avoid duplicates. Without
  one, that part just stays off.

## Make it yours

Everything is a file you can change. The kernel, the skills and the hooks all
live in the repo. `/debug` opens an audit mode for fixing the OS
itself, and `/flag` records "that looked wrong" for later.

## License

Apache-2.0. See [LICENSE](LICENSE).

If something here is confusing, wrong, or just annoying, open an issue. I'd
rather know.
