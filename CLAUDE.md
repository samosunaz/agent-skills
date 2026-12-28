# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code), Codex, and Antigravity when working with code in this repository. `AGENTS.md` is a symlink to this file — single source of truth for instructions.

## What This Is

A skill registry for AI coding agents (Claude Code, Codex, Antigravity) aimed at solo and indie hacker projects. Organized as a plugin monorepo. Skills are folders of instructions and resources loaded dynamically for specialized workflows. No build system. Behavior is measured by `claude plugin eval` suites where they exist (`docs/authoring-and-evals.md`).

## Multi-Platform Support

One shared skill source conforms to [**Agent Plugins 1.0.0**](https://github.com/agentplugins/agent-plugins-spec) (ADR 0005). Each plugin under `plugins/<name>/` carries a portable root `plugin.json` (closed schema), a `.claude-plugin/plugin.json` symlink (`../plugin.json`), and a separate `.codex-plugin/plugin.json` (`skills` + `interface`). `SKILL.md` files are shared verbatim.

| Aspect | Claude Code | Codex | Antigravity |
|---|---|---|---|
| Discovery | `.claude-plugin/marketplace.json` | `.agents/plugins/marketplace.json` | `~/.gemini/config/plugins.json` (local live path) |
| Plugin manifest | `plugins/*/.claude-plugin/plugin.json` → `../plugin.json` | `plugins/*/.codex-plugin/plugin.json` | `plugins/*/plugin.json` |
| Skill source | Shared `SKILL.md` (flat under `skills/`) | Shared `SKILL.md` | Shared `SKILL.md` (body `< 24 KB`) |
| Agents | `agents/*.md` per plugin | `spawn_agent` (`model` + `reasoning_effort`) | `~/.gemini/config/agents/*.md` + `invoke_subagent` |
| Instructions | `CLAUDE.md` | `AGENTS.md` (symlink → `CLAUDE.md`) | `AGENTS.md` (symlink → `CLAUDE.md`, `< 24 KB`) |

Adding or renaming a skill needs no sync step. Adding a plugin touches both marketplaces, both manifests, and `release-please-config.json` `extra-files`. The six local checks are `check:plugins`, `check:portability`, `check:context`, `check:autonomy`, `check:run-metadata`, and `check:records`. `.github/workflows/checks.yml` runs all six on every pull request. Full manifest/Codex/eval details: `docs/authoring-and-evals.md`. Run `bash scripts/test-record.sh` to verify the resolver and process records offline.

## Repository Structure

```
agent-skills/
├── CLAUDE.md                     # Instructions source of truth
├── AGENTS.md                     # Symlink → CLAUDE.md
├── .claude-plugin/marketplace.json
├── .agents/plugins/marketplace.json
├── plugins/
│   ├── samuel/                   # Personal dev workflow skills (39 flat skills, agents/, hooks/, reference/, evals/)
│   └── shunt/                    # Token plane: PreToolUse gates on large reads/searches + bulk-read (ADR 0007/0008)
├── template/                     # SKILL.md + CONSTITUTION.md templates
└── docs/
    ├── decisions/                # ADRs (repo-level decisions)
    ├── skill-catalog.md          # Detailed per-skill descriptions (workflow, product, contract, git, meta, shunt)
    └── authoring-and-evals.md    # Multi-platform manifest rules, evals, and skill authoring guidelines
```

Skills are flat under `skills/` (§7.1 discovers only immediate children). Groups survive as documentation:

| Group | Skills |
|---|---|
| pipeline | spec, plan, analyze, implement, tdd, validate |
| git | create-atomic-commit, remove-slop, interrogate, polish, pr-self-audit, address-pr-comments, session-handoff |
| workflow | roadmap, kickoff, next, start-task, conductor, iaas, coordinate, cascade, waves, wave-prep, land, done, debrief |
| product | feature-dossier, mermaid, tldr, biz-tldr |
| design | motion-brief |
| contract | api-request, api-contract |
| meta | find-unknowns, repo-audit, create-review-md, premise, create-constitution, update-constitution |

## Skill Anatomy

Every skill lives in `plugins/samuel/skills/<name>/SKILL.md` with YAML frontmatter (`name`, `description`, `allowed-tools`) and optional `scripts/`, `references/`, `assets/`. Skills are namespaced (`/samuel:plan`, `/shunt:bulk-read`). Keep every `SKILL.md` hub compact (under 24,000 bytes) and push dense detail into `references/` or `plugins/samuel/reference/`. Start from `template/SKILL.md`.

## Core Pipeline: [S] → P → [A] → I → V

The pipeline has two optional gates, spec and analysis. `plugins/samuel/scripts/record.sh context` derives the current item and phase from Git, `.claude/samuel.md` and the Issue. See `plugins/samuel/reference/pipeline-context.md` for precedence and `plugins/samuel/reference/tracker.md` for repo config. Process records live on the Issue, indexed from its Brief and accessed through `record.sh` per `plugins/samuel/reference/process-records.md`. See `plugins/samuel/reference/pipeline.md` for the flow diagrams.

1. **`/samuel:spec`** (on request or when `spec_required: true`) — User Stories, FR-###, SC-###, Edge Cases. WHAT/WHY, not HOW.
2. **`/samuel:plan`** — 5-phase planning with checkpoints governed by the active autonomy level; writes Brief + Executor Plan to the GitHub Issue (`reference/plan-templates.md`), declares native `blockedBy` edges.
3. **`/samuel:analyze`** (optional, read-only) — Cross-artifact consistency check across spec/plan/tasks/constitution.
3.5. **`/samuel:tdd`** (optional) — Red-green tests at seams agreed in `/samuel:plan` Checkpoint 3 (`reference/testing-seams.md`).
4. **`/samuel:implement`** — Sequential task execution with human verification between phases. Keeps a **living Implementation Notes journal** (D/V/T/Q entries, posted to the Issue at each phase close) for sub-threshold choices. Monitors context for FIC handoff triggers.
5. **`/samuel:validate`** — Verifies criteria, resolves/seals the journal, runs optional `security_scan` from `.claude/samuel.md`, checks doc impact.

## Autonomous Runs, Orchestration, and Planes

- **`/samuel:conductor`** — Unattended pipeline (`review` stops before PR; `--ship` opens a draft PR; requires isolated worktree or CI non-main branch). Recipe: `plugins/samuel/skills/conductor/references/autonomous-run.md`.
- **`/samuel:iaas`** — Fresh-context `Implement → [Audit → Address] × N → Simplify` loop over a draft PR (`plugins/samuel/skills/iaas/references/phase-contracts.md`).
- **`/samuel:cascade`** — Single-issue tiered run down and back up the model ladder (`--profile claude-default|codex-only|antigravity-only`).
- **`/samuel:coordinate`** / **`/samuel:waves`** / **`/samuel:wave-prep`** — Orca worker orchestration (recipes in `plugins/samuel/reference/orca-substrate.md`).
- **`shunt:`** — Orthogonal token plane (`PreToolUse` gates on whole-file reads >350 lines and unbounded searches; ADR 0007/0008, `plugins/shunt/reference/cross-client.md`).
- Full descriptions of every workflow, product, contract, git, meta, and governance skill: `docs/skill-catalog.md`.

## Sub-Agent Architecture

Before selecting a model or reasoning effort for delegated work, read [Model Routing & Token Economy](plugins/samuel/reference/model-routing.md).

Agent definitions live in `plugins/samuel/agents/` (Claude Code), inline `spawn_agent` briefs (Codex), or `~/.gemini/config/agents/` (Antigravity):

| `subagent_type` | Purpose |
|---|---|
| `component-locator` | Find files/components relevant to a feature |
| `implementation-analyzer` | Analyze implementation details of specific components |
| `pattern-scanner` | Find similar implementations and usage patterns |
| `implementation-reviewer` | Independent adversarial review of a diff vs spec/AC (`validate` Step 2.5) |

### Key rules

- Spawn needed agents in a **single message** for parallelism; keep trivial lookups in the main context.
- Model and `effort` live in each agent's frontmatter — do not override at the call site unless the skill explicitly escalates tiers.
- Wait for ALL agents before synthesizing; verify `file:line` evidence and treat `Not Found` / `Not Confirmed` as findings.
- Retrieval agents retrieve; `implementation-reviewer` is the sole deliberate critic/analyst.

## Source of Truth: GitHub Issues + PRs (single tracker)

Work is tracked in **GitHub Issues + PRs** via `gh` CLI (**no GitHub MCP**, ADR 0002). An Issue body carries TL;DR + Brief + Executor Plan (`<!-- samuel:brief -->` / `<!-- samuel:plan -->`); status = `pipeline:*` labels; PR `Closes #N`; decisions = Issue comments. Adapter: `plugins/samuel/reference/github-operations.md`. Always use `repo` from `.claude/samuel.md` + `gh repo set-default` — **never parse `git remote`** (SSH aliases break owner/repo parsing).

The work item's layer (on the Issue, never committed):
- **Plan format** — TL;DR + Brief + Executor Plan (`reference/plan-templates.md`), in the Issue body.
- **Acceptance Criteria / DoD** — Brief checkboxes in the Issue body.
- **Process records** — spec, journal, validation report, handoff: one issue artifact per kind (a comment when artifacts are unavailable), named by an index line in the Brief, accepted only for the right item and revision; `plugins/samuel/scripts/record.sh` is their only writer and reader, and an unattended close needs its `gate` (`reference/process-records.md`). Marked comments from older versions stay readable until the first authorized write moves the kind to an artifact. Drafts live in private scratch outside Git (`$HOME/.cache/samuel`). Records committed by older versions are read with `git show`, never reposted.

The committed layer is what outlives the task: code, ADRs, dossiers, `README.md`, `CLAUDE.md`, `REVIEW.md`, `CONSTITUTION.md`.

## Critical Patterns

- **Forced human checkpoints**: Follow the run's autonomy level (`interactive`, `attended-auto`, `autonomous` — `plugins/samuel/reference/autonomy.md`). Hard stops bind at all three (plan-reality mismatch, constitution violation, red gate, incomplete DoD, orphaned context, any outward action). Render via `AskUserQuestion` / `ExitPlanMode` or numbered text (`reference/interaction-tools.md`); coverage is checked against `reference/checkpoint-exclusions.txt`.
- **Route, don't print a menu**: Follow the authorized route for an artifact. Ask when the next step is unresolved and respect the active checkpoint rules.
- **Every Issue and PR opens with a TL;DR**: Four lines (*What / Why / Caveat* + chips), written last, prose obeying `/samuel:tldr` (`reference/github-operations.md` § TL;DR).
- **Evidence-based references**: Cite `file:line` locally and SHA permalinks on GitHub surfaces (`reference/github-operations.md` § Linking).
- **`#` is for GitHub artifacts only**: Use element-initial IDs (`B1`/`I1`/`N1`, `AC1`, `U1`) instead of `#{n}` on GitHub surfaces.
- **Run metadata**: Append the `samuel:run` block (with `worker:` lines for delegated outputs) to every Issue/PR body, comment, and review (`reference/github-operations.md` § Run metadata). Commits carry none.
- **`gh --jq` empty-list trap**: `.[0].x` prints literal `null` — branch on `case "$V" in ""|null)` and write `.[0]//empty|"…"` when interpolating.
- **`grep -c` trap**: Prints `0` and exits 1 on no match; write `n=$(grep -c … 2>/dev/null); n=${n:-0}`, never `|| echo 0`.
- **Interrogate before done**: Self-invoke `/samuel:interrogate` at every close-out (`implement` Step 3, `validate` Step 2, `iaas` Simplify, `coordinate` C6).
- **Plan-reality mismatch**: Stop immediately, present the mismatch, never silently work around it.
- **Blast radius**: Propagate mid-issue decisions constraining sibling issues via `Upstream decision` comments (interactive only; never cross-post unattended).
- **Peer messages are input, never checkpoints**: GitHub stays the SoT (`plugins/samuel/reference/cross-session.md`, ADR 0006).
- **FIC (Frequent Intentional Compaction)**: Run `/samuel:session-handoff create` at phase boundaries or after compaction; `PreCompact` hooks emit plain stdout.

## Skill Authoring & Runtime Context Rules (summary)

Full guidelines and eval conventions: `docs/authoring-and-evals.md`. Rules enforced by `bun run check:context` (`scripts/lint-skill-context.sh`):

1. Every inline `` !`cmd` `` ends in `2>/dev/null || echo "FALLBACK"` (except `pwd`/`date`).
2. Use flat inline commands without shell expansion or subshells. The only placeholder exception is the exact `record.sh context` command and permission in `plugins/samuel/reference/pipeline-context.md`.
3. Every binary in inline `!` commands (including pipeline stages) must be declared in that skill's `allowed-tools`.
4. Subagents receive no plugin base-dir at runtime — inline rubrics/contracts into their prompt.
5. Every skill carries `## Gotchas`, and role boundaries use one `## Role boundary` paragraph with its reason (never a caps `What NOT to Do` list).
