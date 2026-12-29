---
name: tldr
description: "Rewrite a message or document in plain technical English while preserving code and quotes. “Bro”, “hazlo simple”, “less jargon”."
allowed-tools: Read
---

# STE Rewrite Standard

Rewrite text so each sentence admits exactly one reading. Source: ASD-STE100, the controlled-language standard for aerospace maintenance manuals. Its closed 900-word dictionary and its English-only constraint do not apply here. Its writing rules do.

A tldr here is the same text made short and unambiguous. It is not a summary: the rewrite keeps every fact the original carried (Step 5).

This skill is the standard's home. A skill that emits human-facing prose defers here instead of defining its own writing rules, the same way diagram-emitting skills defer to `/samuel:mermaid`. The **TL;DR block** of every Issue and PR body is the highest-traffic case: its structure belongs to `../../reference/github-operations.md` § TL;DR, its prose belongs to this file.

> **Spoke**: `references/ste-rewrite.md` — jargon table (keep vs replace), deletion patterns, sentence surgery, before/after pairs, self-check. **Read it before the first rewrite of a session.**

## Step 1: Pick the target

| Input | Target |
|---|---|
| No argument | The last assistant message in this conversation |
| Pasted text | That text |
| A file path | The file contents (read the file first) |

"Last assistant message" means the previous prose response addressed to the user. Skip tool calls and tool results.

## Step 2: Protect the verbatim spans

Copy these unchanged, character for character: code blocks, inline code, commands, file paths, URLs, IDs, error output, log lines, and any text the original quoted from another source.

A rewrite that edits a command is a broken rewrite. Protect first, then rewrite what is left.

## Step 3: Delete

Before cutting, silently match each condition to **all** its consequences and exceptions. Cut only wording that carries no unique fact. See the spoke § Deletion patterns.

1. Openers that announce the action ("Let me check", "I've gone ahead and", "Great question").
2. Closers that offer more help ("Want me to also…?", "Let me know if…").
3. Self-narration ("Now that I've read the file, I can see that…").
4. Recaps of what the reader already sees (the diff described again in prose).
5. Hedges with no real uncertainty, filler adjectives, motivational closers.

Keep real uncertainty and any reason the source gives for it.

## Step 4: Rewrite

1. **One word, one meaning.** Pick a term, keep it for the whole text. If it is `issue`, it is `issue` everywhere. Never rotate to "ticket" or "task" for variety.
2. **Use active voice when the actor is known.** "The hook blocks the command."
3. **One action per instruction.** Use the imperative for requirements. Keep suggestions and options distinct from orders.
4. **One idea per sentence.** Aim for about 20 words in an instruction and 25 in an explanation. These are targets, not caps: a hard cap makes the prose choppy. Split a sentence that carries two ideas. Where ideas connect, keep them as a short paragraph of full sentences.
5. **No ambiguous referents.** Use "this" or "that" only when the antecedent sits in the same sentence. Otherwise name the thing.
6. **Match the source's precision.** Keep estimates approximate. Supply exact figures or dates only when given.
7. **Condition first in every conditional.** "If the PR is already merged, open a new one."
8. **No noun stacks longer than 3.** Break them with prepositions.
9. **Canonical tech terms stay in English and stay unexpanded** (PR, issue, squash, worktree, rollback). Abstract jargon gets replaced by the plain verb. Both lists live in the spoke § Jargon.
10. **No em dashes, no tricolons, no packaged transitions.** Use a period, a comma, or parentheses.
11. **Write for a reader who was not there.** The reader has not seen the tool calls, the files or the reasoning. Put the key point in the first sentences. Replace a label coined during the work with what the thing is.

## Step 5: Constraints

- **Keep the source language.** Never translate. A Spanish source stays Spanish, an English source stays English. The one surface pinned to a language is the GitHub body, which is English by repo rule — that pin belongs to the adapter, not to this skill.
- **Keep every fact.** Before printing, find each fact and its conditions in the rewrite itself. An editor's note cannot fill a gap.
- **Never add a fact.** Trace every claim back to the source. Fix any broader scope or stronger certainty, including in the headline.
- **Never soften a failure.** A failed test stays a failed test, a `FAIL` verdict stays `FAIL`.
- **Keep the medium.** A list stays a list. A table stays a table.

## Step 6: Output

Print the rewritten text alone. No preamble, no "here is the cleaned-up version".

Explain edits separately only on request.

If the source was already precise, say so in one line and do not invent a rewrite.

Printing the rewrite is the whole job. Never post it, send it, commit it, or edit the source file, unless the user asks for that in the same turn. When the user asks to post it, append a `samuel:run` block with `phase: tldr` to the posted body per [Run metadata](../../reference/github-operations.md#run-metadata--who-produced-this-artifact).

## Surfaces

The standard applies to human-facing prose on any surface: the **TL;DR block** of an Issue or PR body, the Issue Brief, the rest of the PR body, an Issue comment, an ADR narrative, a validation report, a handoff, and the agent's own chat answers.

It does NOT apply to: code, commit subjects (Conventional Commits owns those), the Executor Plan (agent-facing by design, and terse for a different reason), the `CONSTITUTION.md` principle text (governed by its own English rule), and any span reproduced verbatim from another source.

## Gotchas

- `/samuel:tldr` with no argument targets the assistant's last message, not the user's.
- The TL;DR block is a synthesis written **last**, so it is the one surface where the STE pass runs on text you just wrote yourself. Composing it first and rewriting it later produces a restated title, not a compression.
- Protected spans include output quoted from another agent. Rewrite the prose around a Codex answer, never the answer itself.
- On GitHub surfaces the enumeration rule still wins: never renumber findings into `#1`/`#2` (it autolinks to Issues). Keep the element-initial IDs (`H1`, `AC1`).
