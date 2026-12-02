#!/usr/bin/env bash
# Frontmatter check — every record under memory/ opens with `---` on
# line 1 and carries `aliases` with at least one entry, and a non-empty
# `updated`.
#
# Without frontmatter a record has no aliases, and without aliases it is not
# findable by the words the user actually uses. This is the mechanism that makes
# "frontmatter or unfindable" a rule rather than a habit.
#
# **The values are checked, not just the keys.** `aliases: []` satisfies a
# presence test and leaves the record exactly as unfindable as no aliases at
# all. A check that passes on
# the shape of a record while its purpose goes unmet is worse than no check,
# because it is still believed.
#
# **One pass.** Forking head, awk, sed and grep once per record is six
# processes a record and grows with the tree. The `Stop` hook runs this on every
# turn that wrote anything, so that cost would be paid by the user's filing and
# not by a batch job. Reading every record in one process is the same check at
# a fixed cost. **Its cases are in `.claude/checks/hooks-refuse.sh`**, so
# rewriting it is safe.
#
# **`memory/` is the live tree.** It holds the live thread records, which are
# the files most likely to be written in a hurry at the end of a long session.
# **A check whose output named only what it had checked and nothing about what
# it had not would hide that gap**, which is why the tree and its count are
# printed.
#
# **`parent:` is resolved.** A typo'd or renamed parent would otherwise point at
# nothing and say nothing. That is the one failure the field is given a check
# to prevent — a dead `parent:` is worse than none, because a record that names
# a trunk is trusted to have one. It resolves into `memory/` and `archive/`.
# Sibling trees are found beside each root given, so the
# test suite's scratch tree resolves against its own siblings and never against
# the real one.
#
# Exempt by design, and the same exemptions in every tree:
#   <root>/diary/**   — reached by date, and the filename is the date
#   <root>/tasks.md   — lines, not a record
# `memory/` has neither today; carrying the rule across means the dense tree
# gets the same exemptions when it grows them, rather than a second set of
# rules nobody remembers writing.
#
# Usage: .claude/checks/frontmatter.sh [dir ...]
# With no arguments it checks memory/. A single directory is still
# a single directory, which is what the test suite passes it.
# Exits 1 if anything is flagged.

set -uo pipefail

exec python3 - "$@" <<'PY'
import os
import re
import sys

roots = [a.rstrip("/") or "." for a in sys.argv[1:]] or ["memory"]

def records(root):
    """Every .md under root, minus the two exemptions, in a stable order."""
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames.sort()
        for name in sorted(filenames):
            if not name.endswith(".md"):
                continue
            path = os.path.join(dirpath, name)
            rel = os.path.relpath(path, root)
            first = rel.split(os.sep)[0]
            if first == "diary" or rel == "tasks.md":
                continue
            yield path

# An alias list is empty when nothing survives the punctuation an empty list is
# made of. `aliases: []` and `aliases: [ , , ]` are both as unfindable as none.
EMPTY = re.compile(r"^[\s,\[\]]*$")

# A `parent:` names one record, by slug, normally as a wikilink and often
# quoted: parent: "[[my-project]]". Anything else is read as a bare slug, so
# both spellings resolve and neither needs a rule of its own.
LINK = re.compile(r"\[\[([^\]|]+)")


def known_slugs(roots):
    """Every record slug reachable from these roots and their sibling trees.

    A `parent:` may point anywhere a record lives — `memory/` or `archive/` —
    so both are indexed. Siblings are taken from each root's own parent
    directory rather than the working directory, which is what keeps a scratch
    tree under /tmp from resolving against the real archive.
    """
    seen = set()
    trees = []
    for root in roots:
        for tree in (root, os.path.join(os.path.dirname(root) or ".", "memory"),
                     os.path.join(os.path.dirname(root) or ".", "archive")):
            real = os.path.realpath(tree)
            if real not in seen and os.path.isdir(tree):
                seen.add(real)
                trees.append(tree)
    slugs = set()
    for tree in trees:
        for dirpath, _, filenames in os.walk(tree):
            for name in filenames:
                if name.endswith(".md"):
                    slugs.add(name[:-3])
    return slugs


fail = 0
counts = []
out = []
slugs = known_slugs(roots)

for root in roots:
    checked = 0
    for path in sorted(records(root)):
        checked += 1
        try:
            # Universal newlines, deliberately. The forking version compared the
            # first line against "---" after `head -n 1`, so a record saved with
            # CRLF read as "---\r" and was rejected as having no frontmatter —
            # a true statement about the bytes and a misleading one about the
            # record, which had aliases and was perfectly findable. Anything
            # edited on Windows can produce those endings, and a check that
            # blocks a turn with a reason nobody can act on is worse than the
            # gap it closes.
            with open(path, encoding="utf-8", errors="replace") as f:
                lines = f.read().split("\n")
        except OSError as e:
            out.append("unreadable (%s): %s" % (e.strerror, path))
            fail = 1
            continue

        if not lines or lines[0] != "---":
            out.append("no frontmatter: %s" % path)
            fail = 1
            continue

        # The frontmatter block: everything up to the closing `---`.
        fm = []
        for line in lines[1:]:
            if line == "---":
                break
            fm.append(line)

        has = {}
        for i, line in enumerate(fm):
            # `parent:` is scanned but never required — most records have none.
            for key in ("aliases", "updated", "parent"):
                if key not in has and line.startswith(key + ":"):
                    has[key] = i

        for key in ("aliases", "updated"):
            if key not in has:
                out.append("missing '%s:': %s" % (key, path))
                fail = 1

        if "aliases" in has:
            i = has["aliases"]
            inline = fm[i][len("aliases:"):]
            # A block list is the `- entry` lines that follow, up to the next key.
            block = False
            for line in fm[i + 1:]:
                if re.match(r"^\s*-\s*\S", line):
                    block = True
                    break
                if re.match(r"^\S", line):
                    break
            if EMPTY.match(inline) and not block:
                out.append("empty 'aliases:': %s" % path)
                fail = 1

        # A key with no value dates nothing.
        if "updated" in has and not fm[has["updated"]][len("updated:"):].strip():
            out.append("empty 'updated:': %s" % path)
            fail = 1

        # A `parent:` that resolves to nothing is the failure the field was
        # given a check to prevent: the record still reads as belonging
        # somewhere, and nothing says otherwise.
        if "parent" in has:
            raw = fm[has["parent"]][len("parent:"):].strip()
            if not raw:
                out.append("empty 'parent:': %s" % path)
                fail = 1
            else:
                m = LINK.search(raw)
                slug = (m.group(1) if m else raw.strip("\"' ")).strip()
                if slug.endswith(".md"):
                    slug = slug[:-3]
                slug = os.path.basename(slug)
                if slug not in slugs:
                    out.append("unresolved 'parent: %s': %s" % (slug, path))
                    fail = 1

    # Printed whether or not it found anything, and that is the point: a tree
    # that has gone missing or been renamed reads as `0 records` rather than as
    # silence, which is how `memory/` went unchecked for a day.
    counts.append("%d under %s/" % (checked, root))

if fail == 0:
    out.append(
        "frontmatter ok — checked %s; every record carries frontmatter, a "
        "non-empty aliases list and a non-empty updated, and every 'parent:' "
        "resolves to a record" % " and ".join(counts)
    )

print("\n".join(out))
sys.exit(fail)
PY
