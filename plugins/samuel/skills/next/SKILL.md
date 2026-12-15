---
name: next
description: "Pull the next prioritized work item (GitHub Issues). Trigger on 'next', 'next task', 'what is next', 'pull task'."
allowed-tools: Bash(gh *) Bash(git branch *) Bash(awk *) Read AskUserQuestion
---

# Next Item

Pull the next prioritized work item from GitHub Issues (the "ready list").

> **Checkpoints:** ask with `AskUserQuestion` when the runtime exposes it; otherwise use the numbered-text fallback — `../../reference/interaction-tools.md`.
> **Autonomy:** which gates below auto-advance, and what gets announced instead of asked — `../../reference/autonomy.md`. An **unattended** run — headless `claude -p`, CI, or `/samuel:conductor` — is `autonomous` and ignores the `Autonomy:` value in Context.

## Context

- Current branch: !`git branch --show-current 2>/dev/null || echo "NO_BRANCH"`
- Autonomy: !`awk '/^autonomy:[ \t]*attended-auto[ \t]*(#.*)?$/{print"attended-auto";f=1;exit} /^autonomy:/{print"interactive";f=1;exit} END{if(!f)exit 1}' .claude/samuel.md 2>/dev/null || awk '/^autonomy:[ \t]*attended-auto[ \t]*(#.*)?$/{print"attended-auto";f=1;exit} /^autonomy:/{print"interactive";f=1;exit} END{if(!f)print"interactive"}' ~/.claude/samuel.md 2>/dev/null || echo "interactive"`
- Ready issues: !`gh issue list --state open --label "pipeline:ready" --limit 100 --json number,title,labels,blockedBy --jq 'sort_by(.number)' 2>/dev/null || echo "UNAVAILABLE"`
- Planned issues: !`gh issue list --state open --label "pipeline:planned" --limit 100 --json number,title,labels,blockedBy 2>/dev/null || echo "UNAVAILABLE"`
- In-progress issues: !`gh issue list --state open --label "pipeline:in-progress" --limit 100 --json number,title 2>/dev/null || echo "UNAVAILABLE"`
- Roadmap now: !`gh issue list --state open --label "roadmap:now" --limit 100 --json number,title 2>/dev/null || echo "UNAVAILABLE"`

> **Tracker**: `../../reference/tracker.md`. Adapter: `../../reference/github-operations.md`.

## Process

Treat `[]` as an empty result and `UNAVAILABLE` as unknown. Retry only the failed read without the stderr redirect or fallback. Verify the intended repository against `.claude/samuel.md` and use explicit `-R owner/name` if needed. Recommend changing the default only after confirming it is missing. If a list hits its limit, repeat with a higher limit before counting candidates. If the queue is incomplete, report the missing list and cause if known. Do not infer a sole candidate or promote work from partial results.

### 1) Check work in progress

If in-progress items exist:

```
You have {N} item(s) in progress:
{list}
Continue one of these, or pull a new one?
```

**WAIT.** To continue, route to `/samuel:start-task {item}`.

### 2) Present available work

From the ready/planned list, sort by:
1. Priority (high → medium → low)
2. Unblocked first (no open dependency)
3. Group related items (same feature/epic)

```
Available work:

1. #{item} — {title}  ({priority})  [{status: ready|planned|triage}]
2. #{item} — {title}  ({priority})

Which one?
```

> Prefer `pipeline:ready` (planned + unblocked); `pipeline:planned` items still need an unmet dep resolved; `pipeline:triage` items have no plan yet (route through `/samuel:plan`). Surface the status so the user knows.

Only a complete queue establishes a sole candidate. If only one is available, still confirm. (attended-auto: announce the sole candidate and pull it.)

### 3) On selection

1. Confirm: `Picking: {item} — {title}`
2. Route to `/samuel:start-task {item}`.

## Edge Cases

- **Empty / nothing ready** → if `roadmap:now` bets exist (Context above), surface them and offer to **promote** one into delivery: `gh issue edit {n} --add-label pipeline:triage --remove-label "roadmap:now"`, expand its `## Opportunity` into a `## Brief`, then `/samuel:plan {n}`. Otherwise offer `/samuel:roadmap` (decide what to build next), `/samuel:plan` (plan a triage item), `/samuel:kickoff` (new project), or capture a new item (`gh issue create`).
- **All done** → `/samuel:validate` pending? `/samuel:debrief`? plan the next phase?
- **All blocked** → list each item and its open blocker; offer to work the dependency first.

## Rules

- **No silent pick.** With more than one candidate, show the options at every level. With exactly one in a complete queue, `attended-auto` pulls it and says so (§ 2).
- **Context awareness.** Show in-progress items before offering new ones.
- **Dependency respect.** Never offer an item with an open dependency. Check `blockedBy.nodes` for open blockers and the Brief for text-only `Depends on:` lines. If the node count differs from `blockedBy.totalCount`, follow the adapter's § Issue dependencies count check. Treat unresolved gaps as blocked and report them.
- **Priority first.** High priority always on top.
- **Run metadata.** An issue body this skill creates or expands carries a `samuel:run` block, `phase: next`, per [Run metadata](../../reference/github-operations.md#run-metadata--who-produced-this-artifact); an expansion replaces that phase's block in its place.

## Gotchas

- Dependencies are item ids — verify the actual id, not a phase number.
