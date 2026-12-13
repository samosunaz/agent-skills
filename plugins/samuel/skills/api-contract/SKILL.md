---
name: api-contract
description: "Document an implemented API endpoint for frontend or mobile consumers with TypeScript, Swift or Kotlin types."
allowed-tools: Bash(awk *) Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" context) Bash(git branch *) Bash(git log *) Bash(git diff *) Bash(git status *) Bash(git config *) Bash(git merge-base *) Bash(grep *) Bash(gh issue *) Read Grep Glob Agent AskUserQuestion
---

# API Contract

Generate a structured API contract: what the backend built, for the **client(s)** that consume it — web frontend and/or native mobile (iOS/Android). Routes, validations, response shapes, and **native types** (TypeScript + Swift/Kotlin). Output is **agent-to-agent and inline by default** (a fenced copy-paste block for the client agent); persisting to GitHub is opt-in.

**Direction:** `backend → web | mobile`. Counterpart: `/samuel:api-request` (client → backend).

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
- `../../reference/contract-templates.md` — templates (full + compact), platform axis, type generation, size heuristic, file patterns
- `../../reference/github-operations.md` — only if the user opts to persist

## Process

### 1) DETECT

- **Item**: from Pipeline (`item`) or ask. For standalone writes resolve `repo` per `../../reference/tracker.md`. Optional.
- **Backend repo**: verify this is a backend (Laravel: `artisan`/`composer.json` `laravel/framework`; Node: `express`/`@nestjs/*`). If a client repo is detected, suggest `/samuel:api-request` instead.
- **Consumers**: who will consume this — `web`, `mobile`, or `both`. Resolve: `--consumers` flag → explicit request or established client evidence → if still unclear ask **"Who consumes this contract? web / mobile / both"**. This decides which native types to emit (TS / Swift+Kotlin / both).
- **API changes**: use "Files changed" from Context (filter with the backend globs in `contract-templates.md`). If neither the request nor the diff identifies the endpoints, ask which to document — the user may be documenting an existing API, not a diff.

### 2) ANALYZE

Spawn agents in a **single message**:

| `subagent_type` | Task |
|---|---|
| `implementation-analyzer` | Read each modified controller/resource/request. Extract: routes, methods, request validation rules, response shape, error handling, status codes. |
| `implementation-analyzer` | Read modified migrations and enums. Extract: new/changed fields, types, defaults, nullable status. |

If a diff is available (not documenting an existing API), also identify: new endpoints, modified response shapes (fields added/removed/changed), new validations, new error responses, semantic changes (a field's meaning changed).

**Wait for ALL agents before proceeding.**

### 3) SIZE — pick format (both inline)

Apply the heuristic in `contract-templates.md`:

- **< 4** → **compact** inline block.
- **≥ 4** → **full** inline contract.

No persistence yet.

### 4) GENERATE (inline)

Build from the **Backend → Client Contract** template in `contract-templates.md`.

- Every field in every table has type **and** nullability **and** description. No `any`/`mixed` unless truly dynamic.
- **Client Types** — generate ONLY for the resolved consumers: TypeScript (web), Swift `struct` + Kotlin `data class` (mobile). Mark `Optional`/nullable **exactly** as the API behaves — a wrong non-null crashes native clients.
- Monetary values: state the unit (cents). Dates: ISO 8601 + timezone. Enums: list every value (stable order — they map to native enums).
- Migration notes only for changes; omit for fully new endpoints. **Flag breaking changes**, and when `mobile`/`both`, call out whether old app versions break (they can't be force-updated).
- Client-side logic: only if the backend returns raw data needing non-trivial processing. Response examples: realistic domain data, not lorem ipsum.

Present the block **inline, fenced for copy-paste**. Then: "Review the contract. Changes? (OK / edit)" — **WAIT.** (attended-auto: deliver inline and finish without asking for review or storage. Revise on request.)

### 5) PERSIST (opt-in)

In interactive mode, offer chat or save. Save only on explicit authorization for the destination: `gh issue comment {item}` with the block, or a new Issue `API Contract: {name}` if none.

On save, append a `samuel:run` block with `phase: api-contract` to the issue comment or the new issue body per [Run metadata](../../reference/github-operations.md#run-metadata--who-produced-this-artifact).

Close with: `Contract {inline | issue #N} · consumers {web|mobile|both} · {N} endpoints, {N} fields · the client agent(s) can consume it directly.`

## Gotchas

- Default is **chat/inline** — do NOT comment on the Issue unless the user explicitly opts in. A request to draft is not permission to publish.
- Nullability is not cosmetic for mobile — Swift/Kotlin crash on a null where the contract said non-null. Read the actual Resource/serializer, don't guess from the migration.
- Form Request / validator rules are the source of truth for validations, not controller comments.
- Enum values: read the actual Enum class, not the migration column type.
- Response examples must match the actual Resource output — read the Resource file.
- Breaking changes with a mobile consumer are higher-stakes than web — old app versions persist; prefer additive changes or a versioned endpoint.
- If no API-relevant files in the diff, don't assume nothing to document — the user may want an existing endpoint documented.
