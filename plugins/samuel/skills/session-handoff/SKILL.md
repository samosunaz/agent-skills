---
name: session-handoff
description: Create or resume handoff records for context compaction between sessions. Use when context is large, switching sessions, or resuming previous work.
allowed-tools: Bash(git branch *) Bash(git log *) Bash(git diff *) Bash(git status *) Bash(git merge-base *) Bash(git rev-parse *) Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" *) Bash(gh *) Bash(awk *) Bash(printf *) Read Write AskUserQuestion
---

# Session Handoff

Create or resume handoffs for Frequent Intentional Compaction (FIC) — a `samuel:handoff` record on the item's Issue, never a committed file. Enables seamless continuation across sessions (including headless/cloud) without losing context.

> **Checkpoints:** ask with `AskUserQuestion` when the runtime exposes it; otherwise use the numbered-text fallback — `../../reference/interaction-tools.md`.
> **Autonomy:** which gates below auto-advance, and what gets announced instead of asked — `../../reference/autonomy.md`. An **unattended** run — headless `claude -p`, CI, or `/samuel:conductor` — is `autonomous` and ignores the `Autonomy:` value in Context.

## Modes

```
/samuel:session-handoff create                  — create handoff from current session
/samuel:session-handoff create 42               — create handoff for a specific item
/samuel:session-handoff resume 42               — resume from item 42's handoff record
/samuel:session-handoff resume "feature name"   — search and resume by keyword
/samuel:session-handoff resume                  — list open items with a handoff and pick one
```

## Context

- Current branch: !`git branch --show-current 2>/dev/null || echo "NO_BRANCH"`
- Autonomy: !`awk '/^autonomy:[ \t]*attended-auto[ \t]*(#.*)?$/{print"attended-auto";f=1;exit} /^autonomy:/{print"interactive";f=1;exit} END{if(!f)exit 1}' .claude/samuel.md 2>/dev/null || awk '/^autonomy:[ \t]*attended-auto[ \t]*(#.*)?$/{print"attended-auto";f=1;exit} /^autonomy:/{print"interactive";f=1;exit} END{if(!f)print"interactive"}' ~/.claude/samuel.md 2>/dev/null || echo "interactive"`
- Commits since main: !`git log --oneline origin/main..HEAD 2>/dev/null || echo "No commits"`
- Files changed: !`git diff --stat origin/main..HEAD 2>/dev/null || echo ""`
- Git status: !`git status --porcelain 2>/dev/null || echo ""`
- Feature: !`awk -v k=feature_slug -v d=NO_FEATURE 'BEGIN{"git branch --show-current"|getline b;if(match(b,/[0-9]+/))f=".claude/task-context/"substr(b,RSTART,RLENGTH)".md";n=0;while(("ls .claude/task-context/ 2>/dev/null"|getline g)>0){n++;o=".claude/task-context/"g}if(f==""||(getline t<f)<0){close(f);f=(n==1)?o:".claude/task-context.md"}close(f);while((getline l<f)>0)if(l~"^"k":"){sub(/^[^:]*: */,"",l);print l;x=1}if(!x)print d}' 2>/dev/null || echo "NO_FEATURE"`
- Phase: !`awk -v k=phase -v d=NO_PHASE 'BEGIN{"git branch --show-current"|getline b;if(match(b,/[0-9]+/))f=".claude/task-context/"substr(b,RSTART,RLENGTH)".md";n=0;while(("ls .claude/task-context/ 2>/dev/null"|getline g)>0){n++;o=".claude/task-context/"g}if(f==""||(getline t<f)<0){close(f);f=(n==1)?o:".claude/task-context.md"}close(f);while((getline l<f)>0)if(l~"^"k":"){sub(/^[^:]*: */,"",l);print l;x=1}if(!x)print d}' 2>/dev/null || echo "NO_PHASE"`
- Repo: !`awk -v k=repo -v d=NO_REPO 'BEGIN{"git branch --show-current"|getline b;if(match(b,/[0-9]+/))f=".claude/task-context/"substr(b,RSTART,RLENGTH)".md";n=0;while(("ls .claude/task-context/ 2>/dev/null"|getline g)>0){n++;o=".claude/task-context/"g}if(f==""||(getline t<f)<0){close(f);f=(n==1)?o:".claude/task-context.md"}close(f);while((getline l<f)>0)if(l~"^"k":"){sub(/^[^:]*: */,"",l);print l;x=1}if(!x)print d}' 2>/dev/null || echo "NO_REPO"`
- Item: !`awk -v k=item -v d=NO_ITEM 'BEGIN{"git branch --show-current"|getline b;if(match(b,/[0-9]+/))f=".claude/task-context/"substr(b,RSTART,RLENGTH)".md";n=0;while(("ls .claude/task-context/ 2>/dev/null"|getline g)>0){n++;o=".claude/task-context/"g}if(f==""||(getline t<f)<0){close(f);f=(n==1)?o:".claude/task-context.md"}close(f);while((getline l<f)>0)if(l~"^"k":"){sub(/^[^:]*: */,"",l);print l;x=1}if(!x)print d}' 2>/dev/null || echo "NO_ITEM"`

> **Tracker**: `../../reference/tracker.md`. **Records**: `../../reference/process-records.md` — the handoff persists as the `samuel:handoff` record on the item's Issue, written and read with `record.sh`.
> **Pipeline state**: `../../reference/task-context.md`. Inside a flow feature, the handoff MUST capture the current `phase` and the status of every process record (spec, plan, journal, validation) with its URL, so a fresh session can resume from the exact pipeline point (`record.sh status` lists every source). Note the `samuel:journal` record's open questions and `living/sealed` status explicitly, and run `record.sh journal sync` first when scratch holds entries the record lacks.

---

# CREATE HANDOFF

## When to Create

- The harness emitted a context warning or already compacted once (the FIC trigger, `implement` § Context Management)
- `/samuel:implement` completes a phase and you want a clean break
- User explicitly requests a handoff
- Switching to a different task/session

## Step 1: Gather Current State

### Identify current task

If a task ID provided as parameter, use it. Otherwise, resolve the active item from `.claude/task-context/{item}.md` (`item`).

### Categorize progress (from the Executor Plan's Steps)

- **Completed**: Steps already closed
- **Current**: the Step in progress
- **Remaining**: everything else

## Step 2: Extract Key Information

### From completed tasks

For each completed task, extract:
- Key file changes (from git or task notes)
- Decisions made
- Patterns discovered

### From current task (if in progress)

- What's been done vs what remains
- Any blockers or open questions
- Relevant file:line references

### From plan document

Load the Executor Plan section from the Issue body (`gh issue view {item} --json body`).

### From git

Commits and file stats are available in Context above.

### From project stats

Read the Acceptance Criteria checkboxes from the Issue body (`gh issue view {item} --json body`) for completion stats. Include in the handoff Progress Summary.

## Step 3: Create the handoff record

Persist the handoff where the next (possibly headless) session reads it, whatever checkout it starts in. First `record.sh read --kind handoff` and keep its `source=` (`none` on exit 3). Then write the body to the draft `record.sh draft --kind handoff` prints and publish it as the `samuel:handoff` record (`../../reference/process-records.md` § Commands). Nothing is committed. With no item there is no Issue to publish to: keep the draft outside the checkout (`$TMPDIR`) and say it is local to this machine.

**Record structure:**

```markdown
**Feature**: [Feature Name]
**Parent Task**: [parent-id] - [parent-title]
**Current Task**: [current-id] - [current-title]
**Created**: [ISO timestamp]
**Records**: plan in the Issue body · journal [URL, living/sealed] · validation [URL or none] · spec [URL or none] (from `record.sh status`)

## Progress Summary

- Total phases: [N]
- Completed: [X]
- Current: [task-title] (in progress / blocked)
- Remaining: [Y]

## Completed Phases

### [TASK-ID]: [Title] — Done

**Key Changes**:
- `file:line` — [brief description]

**Notes**: [relevant implementation notes]

## Current Task

**Task**: [current-id] - [title]
**Status**: In Progress

**What's Done**:
- [completed work items]

**What Remains**:
- [remaining work items]

**Blockers** (if any):
- [blocker description]

## Remaining Tasks

- [ ] [TASK-ID]: [title]
- [ ] [TASK-ID]: [title] (depends on [TASK-X])

## Key Learnings

**Technical Discoveries**:
- [pattern found at file:line]

**Decisions Made**:
- [decision]: [rationale]

**Issues Encountered**:
- [problem]: [resolution]

## Files Modified

- `path/to/file.ts` — [what changed]

## How to Resume

Option 1 — Continue current task:
  /samuel:session-handoff resume [item]

Option 2 — Start next task:
  /samuel:implement [next-task-id]

Option 3 — Implement all remaining:
  /samuel:implement [parent-task-id]
```

## Step 4: Publish

The script writes the marker, the header (`Status` = the current `phase`) and the `samuel:run` block from its run flags (`--phase session-handoff`, per [Run metadata](../../reference/github-operations.md#run-metadata--who-produced-this-artifact)):

```bash
record.sh publish --repo [repo] --item [item] --kind handoff --status [phase] --body-file [draft] \
  --phase session-handoff --agent [agent] --model [model] --effort [effort] \
  --on-fail [comment|stop] --expect [source from the read above]
```

Publishing needs the run's authority (`../../reference/process-records.md` § Authority to publish); without it keep the draft and report the record as unposted. Exit 8 means another session published a handoff after your read: read it, reconcile, and publish again. Exit 8 `CONFLICT: UNVERIFIED` instead means the indexed handoff has a creator or editor this login cannot trust: rerun the same publish (same `--expect`) with `--take-over` and announce it in one line (old creator, kept as history, nothing inherited), § Recovery. Any non-zero exit or an unposted draft is a failed handoff: say so, name the draft's path, and do not recommend a new session until it is published.

## Step 5: Present to User

```
Handoff created.

Record: [url]
Progress: [X]/[N] phases completed
Current:  [current-task-title]
Remaining: [Y] phases

To resume in a new session:
  /samuel:session-handoff resume [item]

Recommendation: start a new session for a clean context.
```

---

# RESUME HANDOFF

## Step 1: Find and Load Handoff

### If an item number or record URL is provided:

Read the item's handoff with `record.sh read --kind handoff` (`../../reference/process-records.md` § Commands). A URL names one version; still compare it with the indexed source the read returns and say so when they differ.

### If keyword provided:

`gh search issues --repo [repo] --state open '[keyword]' --json number,title`, then `record.sh read --kind handoff` for each hit (exit 3: no handoff). If multiple have one, present the list. If one, load it.

### If no parameter:

Use `Item` from Context. `NO_ITEM` → run the keyword search above without a keyword and present the list.

## Step 2: Verify Current State

Don't assume the handoff state is current. Accept the record first (`../../reference/process-records.md` § Accept or reject): a non-zero read, another item, or `verified=no` stops the resume. Then run `record.sh journal open` in this checkout to load the published journal into its own scratch (exit 8 names what to reconcile; exit 4 `UNVERIFIED` → `journal open --take-over`, announced in one line, § Recovery), and use the read's `ancestry` plus "Commits since main", "Git status" and `git log --oneline {Reviewed SHA}..HEAD` to compare:
- Are completed tasks still Done?
- Did the current task status change?
- Were there commits after the handoff?

## Step 3: Present Status and Options

```
Resuming from handoff [url] (created [date])

Progress:
  Completed: [X] phases
  Current:   [task-title] ([status])
  Remaining: [Y] phases

Changes since handoff:
  [any new commits or status changes, or "none"]

Key learnings from previous session:
  - [learning 1]
  - [learning 2]

Options:
  1. Continue current task: [current-task-id] - [title]
  2. Next available task: [next-task-id] - [title]
  3. Run all remaining: /samuel:implement [parent-task-id]
  4. Review plan first

How do you want to proceed?
```

**WAIT for user choice.** (attended-auto: take option 1 — continue the current task — and say which task and which handoff it resumed from. Resuming is what `resume` was invoked to do; the menu exists for the times that assumption is wrong, and naming the task is what lets the reader catch it. If the handoff's task is already closed, or option 1 cannot be resolved, fall back to asking: an unresolvable resume is a stale map, not an obvious default.)

## Step 4: Execute User Choice

Route to the appropriate action based on user selection.

---

## Error Handling

### Handoff not found

```
No handoff found for [id/keyword].

Open items with a handoff record:
[list from the keyword search, without a keyword]

Provide the item number, the record URL, or a keyword.
```

### Task state mismatch

```
Task state changed since the handoff:

Handoff said: [task-id] was [status]
Current state: [task-id] is [different-status]

This may indicate work in another session or manual changes.
Proceeding with current state.
```

---

## Guidelines

1. **Conciseness**: Include key information only. Reference files with `file:line`, not code blocks.
2. **Actionability**: Clear resume instructions with specific task IDs and commands.
3. **Context preservation**: Capture decisions, patterns, constraints, and blockers.
4. **Verify before assuming**: Always check current task state, don't trust handoff blindly.
5. **GitHub is the state surface**: items, decisions, progress and process records (journal, handoff) live in GitHub Issues, labels, and PRs. Scratch is a draft, never the state.

## Gotchas

_Add a line each time Claude trips on something._

- The handoff record must be self-contained — the resuming session has zero context from this one.
- Always verify task state on resume — don't trust handoff blindly. Commits may have happened between sessions.

## Pipeline Integration

```
/samuel:plan → /samuel:implement → [handoff] → [new session] → /samuel:session-handoff resume → /samuel:implement → /samuel:validate → /samuel:done
```

Handoffs are natural breakpoints in the implementation flow. They happen between phases or when context gets large.
