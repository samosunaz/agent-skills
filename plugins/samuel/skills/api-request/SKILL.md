---
name: api-request
description: "Specify a new backend endpoint needed by a web or mobile client. “Necesito un endpoint para la app”."
allowed-tools: Bash(awk *) Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" context) Bash(git branch *) Bash(git log *) Bash(git diff *) Bash(git status *) Bash(git config *) Bash(git merge-base *) Bash(grep *) Bash(gh issue *) Read Grep Glob Agent AskUserQuestion
---

# API Request

Generate a structured API spec: what a **client** — web frontend **or** native mobile (iOS/Android) — needs from the backend. Endpoints, data shapes, flows, error→UI mapping. Output is **agent-to-agent and inline by default** (a fenced copy-paste block for the backend agent); persisting to GitHub is opt-in.

**Direction:** `web | mobile → backend`. Counterpart: `/samuel:api-contract` (backend → client).

> **Checkpoints:** ask with `AskUserQuestion` when the runtime exposes it; otherwise use the numbered-text fallback — `../../reference/interaction-tools.md`.
> **Autonomy:** which gates below auto-advance, and what gets recorded instead of asked — `../../reference/autonomy.md`. An **unattended** run — headless `claude -p`, CI, or `/samuel:conductor` — is `autonomous` and ignores the `Autonomy:` value in Context.

## Context

- Autonomy: !`awk '/^autonomy:[ \t]*attended-auto[ \t]*(#.*)?$/{print"attended-auto";f=1;exit} /^autonomy:/{print"interactive";f=1;exit} END{if(!f)exit 1}' .claude/samuel.md 2>/dev/null || awk '/^autonomy:[ \t]*attended-auto[ \t]*(#.*)?$/{print"attended-auto";f=1;exit} /^autonomy:/{print"interactive";f=1;exit} END{if(!f)print"interactive"}' ~/.claude/samuel.md 2>/dev/null || echo "interactive"`
- Branch: !`git branch --show-current 2>/dev/null || echo "NO_BRANCH"`
- Git user: !`git config user.name 2>/dev/null || echo "unknown"`
- Pipeline: !`bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" context 2>/dev/null || echo "NO_ITEM"`
- Merge base: !`git merge-base origin/main HEAD 2>/dev/null || echo "NO_BASE"`
- Files changed: !`git diff --name-only origin/main..HEAD 2>/dev/null || echo ""`

## Pre-requisites

Read as needed:
- `../../reference/contract-templates.md` — templates (full + compact), platform axis, size heuristic, file patterns
- `../../reference/github-operations.md` — only if the user opts to persist

## Process

### 1) DETECT

- **Item**: from Pipeline (`item`) or ask. For standalone writes resolve `repo` per `../../reference/tracker.md`. Optional — a spec can exist with no tracked item.
- **Requesting platform**: `web` or `mobile` (native iOS/Android). Resolve: `--platform` flag → repo markers (`package.json` with a web framework = web; `*.xcodeproj`/`Package.swift`/`build.gradle` + `*.swift`/`*.kt` = mobile) → else ask **"From web or mobile?"**. This drives type generation and platform concerns downstream.
- **What's being built**: use the supplied flow and relevant code. Inspect the UI and API calls directly when the scope is clear. Use `component-locator` for unresolved cross-component questions.

### 2) GATHER

**From code** (if files changed): what the UI renders, what calls already exist, what data is missing.

Reuse the stated flow, missing data, priority and edge cases. Ask together only about unresolved details that change the request. Mark optional unknowns explicitly.

**If platform = mobile**, also probe the mobile-specific concerns from `contract-templates.md` (Platform axis): pagination/infinite-scroll, payload size, image variants, backward compatibility with old app versions, offline handling.

### 3) SIZE — pick format (both inline)

Score: endpoints needed (+3 each), data points (+1 each), flow branches (+1 each).

- **< 4** → **compact** inline block.
- **≥ 4** → **full** inline spec.

No persistence yet — both outputs are copy-paste blocks.

### 4) GENERATE (inline)

Build from the **Client → Backend Spec** template (full or compact) in `contract-templates.md`.

- **Mermaid mandatory** for full scope — `sequenceDiagram` for linear flows, `flowchart` for branching. One focused diagram per flow, drawn to `../../reference/mermaid-style.md` (hub `/samuel:mermaid`).
- Follow REST conventions and match existing route patterns.
- Response shapes: exact fields with types — be precise, never "all the user data".
- Error handling: map each error to concrete client behavior (toast, inline, redirect, retry, offline).
- **Client Context**: web → ASCII component sketch; mobile → screen + section description. The backend agent needs to see WHY the shape matters.
- Open Questions: genuine unknowns the backend must decide.

Present the block **inline, fenced for copy-paste**. Then: "Review the spec. Changes? (OK / edit)" — **WAIT.** (attended-auto: deliver inline and finish without asking for review or storage. Revise on request.)

### 5) PERSIST (opt-in)

In interactive mode, offer chat or save. Save only on explicit authorization for the destination: `gh issue comment {item}` with the block, or a new `pipeline:triage` Issue `API Spec: {name}` if none.

On save, append a `samuel:run` block with `phase: api-request` to the issue comment or the new issue body per [Run metadata](../../reference/github-operations.md#run-metadata--who-produced-this-artifact).

Close with: `Spec {inline | issue #N} · platform {web|mobile} · {N} endpoints, {N} data points · the backend agent can consume it directly.`

## Gotchas

- Default is **chat/inline** — do NOT comment on the Issue unless the user explicitly opts in. A request to draft is not permission to publish.
- Mermaid must be valid — declare every `participant` in sequence diagrams before use.
- Check existing routes before proposing a new endpoint. Prefer reuse when they meet the requirements. Use `pattern-scanner` if the route search needs broader context.
- ASCII UI sketches: use box-drawing chars (─ │ ┌ ┐ └ ┘), not dashes/pipes.
- Mobile ≠ mobile web — it's native iOS/Android. Ask only if the platform is ambiguous, since the concerns (nullability, backward-compat, payload size) differ from web.
- If the user is in early ideation (no code), skip `component-locator` and go straight to the gather conversation.
