# Multi-Platform Portability, Evals, and Skill Authoring

Detailed conformance rules, eval runner conventions, and skill authoring guidelines for `samuel` and `shunt` (split out from `CLAUDE.md`).

## Multi-Platform Manifest Rules (Agent Plugins 1.0.0)

This repo targets **Claude Code**, **OpenAI Codex**, and **Google Antigravity** from one shared skill source, and conforms to [**Agent Plugins 1.0.0**](https://github.com/agentplugins/agent-plugins-spec) (ADR 0005).

- Adding or renaming a skill needs no sync step — the plugin dir is the only source. Adding a **plugin** touches five files: both marketplaces (`.claude-plugin/marketplace.json`, `.agents/plugins/marketplace.json`), its root manifest, its Codex manifest, and `release-please-config.json` `extra-files` (a manifest missing from `extra-files` freezes that plugin's version silently; `scripts/validate-plugins.sh` fails the pre-commit hook on that gap and on version drift).
- Codex ignores Claude-specific frontmatter fields (`allowed-tools`, `model`). Skills that shell out with `${CLAUDE_PLUGIN_ROOT}` (`repo-audit`, `create-review-md`) resolve only under Claude Code — Codex needs the path passed another way.
- **Three manifest files, two contents.** `plugin.json` at the plugin root is the portable one (§5): a **closed** field set — `$schema`, `name`, `version`, `description`, `author`, `homepage`, `repository`, `license`, `keywords`, `extensions`, and nothing else. `.claude-plugin/plugin.json` is a **symlink to `../plugin.json`**, so Claude Code and a conformant client never drift. The one exception is a plugin with hooks modules (`nx-panel`): `claude plugin validate` loses the module's state contract behind a symlinked manifest, so it carries a regular file identical to the root manifest, tracked in `extra-files`, and it is Claude Code only (no Codex manifest, no Codex marketplace entry). Codex needs two fields the closed schema forbids, so `.codex-plugin/plugin.json` stays a separate regular file:

| Field | `plugin.json` (portable) | `.codex-plugin/plugin.json` |
|---|---|---|
| `skills` | not permitted — discovery is positional (§7.1) | **string** path (`"./skills/"`) |
| `interface` | not permitted | required block: `displayName`, `shortDescription`, `longDescription`, `developerName`, `category`, `capabilities`, `defaultPrompt` |

- `scripts/check-agent-plugins.sh` gates the four rules a client enforces at load time (root manifest, skill depth, path containment, resolvable relative references) in the pre-commit hook.
- The Codex marketplace entry needs `policy.installation` **and** `policy.authentication` (`ON_INSTALL` \| `ON_USE`) plus `category` on every plugin — the validator mirrors the workspace ingestion schema. Its `source.path` is relative to the **repo root**, not to the marketplace file: `./plugins/<name>`, never `../../plugins/<name>`. Spec: [`plugin-json-spec.md`](https://github.com/openai/codex/blob/main/codex-rs/skills/src/assets/samples/plugin-creator/references/plugin-json-spec.md).
- Codex's optional companion files are `.mcp.json` (`mcpServers`) and `.app.json` (`apps`) — this repo declares neither. `hooks` **is** accepted: `.codex-plugin/plugin.json` may name a hooks file by path, and `shunt` declares one (verified against Codex CLI 0.154.0 — `codex plugin add` installs the manifest without complaint). That version reads the field and runs no handler from it, so a plugin's gate is installed per repo until that changes (`plugins/shunt/scripts/install-codex.sh`). There is no OpenAPI document anywhere in the plugin contract; the only YAML is a per-skill `<skill>/agents/openai.yaml` carrying Codex-side presentation metadata (`interface.display_name`, `interface.short_description`, optional `icon_small`/`icon_large`/`brand_color`/`default_prompt`, `policy.allow_implicit_invocation`, `dependencies.tools`). It is optional and unused here; the `agents/` directory at plugin root is Claude sub-agents, unrelated.

## Evals: measuring whether a skill earns its context

`claude plugin eval` (Claude Code ≥ 2.1.269) measures agent behavior. Run `bash scripts/test-record.sh` separately for offline record and context tests. A suite lives in **`plugins/<plugin>/evals/`**, one directory per case (`prompt.md` + `graders/*.md`, plus `case.yaml` when the case needs a fixture). That path is not a preference: the documented override `"experimental": {"evals": ...}` cannot go in `plugin.json` without breaking the closed field set `bun run check:portability` enforces, and `.claude-plugin/plugin.json` is a symlink to it.

- `bun run eval:samuel` · `bun run eval:shunt` — the full measurement: 3 runs per case per arm. Each case runs again with no plugin loaded, and `Δ` (with minus without) is what the plugin contributed. Expect roughly $2 per plugin per full run, a few minutes each. Both scripts pass `--no-publish`: publishing the HTML report to claude.ai is the runner's default, and the report carries every prompt and reply.
- Iterate with `--case <name> --ablation none --runs 1` (one arm, one run, ~$0.20). Measure with the defaults.
- **A case with a `scaffold_script` needs `--scaffold`, which is off by default and which `--trust-plugin` does not imply.** Without it the fixture is never copied, the agent finds an empty workspace, and the case scores 0 without erroring. `eval:samuel` and `eval:shunt` carry the flag; a hand-built command must too.
- **Grade structure with `regex`, prose with `llm`.** In `tldr-rewrite` and `tldr-rewrite-explain`, the regex checks the unchanged code block. The factuality rubric checks that the ID reaches the customer. Only the second request asks for an explanation, so the two cases share the factual checks and grade the note separately. Use Claude Code ≥ 2.1.299 for these cases to honor `disallowed_tools`.
- **Check fidelity both ways.** A complete list of facts can still hide an unsupported headline. A correct deadline can still lose a consequence. The email cases test both errors. `tldr-rewrite-scope` checks the same boundaries in Spanish. `tldr-rewrite-uncertainty` distinguishes a possible cause from a finding and an optional retry from an instruction.
- **A grader must fail on material the case did not ask for.** Every mermaid grader passes on the example inside the style spoke, which the case grants `Read` on, so `domain-anchored` ties the diagram to the asked process. A Δ carried by the most cosmetic rule in a skill misreports what the skill contributes.
- Give each case a result check and a trajectory check. [Claude Code](https://code.claude.com/docs/en/plugin-evals#score-against-the-no-plugin-baseline) normally excludes `tool_used: Skill` and `arm: with-only` from two-arm scores. With `--ablation none` both count. Before attributing results to `tldr`, check `skill-fired` and `read-reference`, then confirm the read succeeded in the trace.
- Cases must not depend on `gh`, auth, or MCP: a run starts in a throwaway home with no credentials, no `CLAUDE.md`, and no other plugin, so a `gh`-shaped case measures the environment instead of the skill. Those need mocks under `evals/mocks/`.

## Skill Authoring Guidelines

### Architecture: Hub-and-Spoke

SKILL.md is a **compact hub** (~80-120 lines, strictly under 24,000 bytes so clients with per-file caps never truncate) that dispatches to spoke files for detail. The hub defines the process (intent-based steps), the spokes contain templates, payloads, and format specs.

**Reference files live in `plugins/samuel/reference/`** and are referenced directly from SKILL.md. Each skill references only the specific sub-files it needs. One source of truth, update once.

### Description: Concise with Trigger Words

```yaml
# Good — action-oriented, key triggers only
description: "Review a PR for bugs, security, and logic errors. High-signal only. Trigger on 'review pr', 'code review', 'revisar pr'."
```

### Intent Over Prescription

Don't micromanage what the agent already knows. Declare the goal and constraints.

### Shell Commands for Runtime Context

Use `!` backtick pattern to inject runtime data before the model reads the prompt.

1. **Every command MUST have `2>/dev/null || echo "FALLBACK"`** to prevent shell runner errors. Exception: `pwd` and `date` never fail — no fallback needed.
2. **No shell expansion in inline `!` commands.** The permission checker rejects shell substitutions and cannot decompose a subshell. Use flat commands with an echo fallback. Claude Code substitutes `${CLAUDE_SKILL_DIR}` before shell evaluation. Rule 4 permits this only for the exact `record.sh context` call and matching permission in `plugins/samuel/reference/pipeline-context.md`.
3. **Every binary a command runs MUST appear in that skill's own `allowed-tools`.** Declare every binary in a pipeline (`Bash(wc *)` and `Bash(xargs *)`). `scripts/lint-skill-context.sh` enforces all rules, including over `template/SKILL.md`.

`bun run check:context` also checks the Agy examples in `model-routing.md` and `antigravity-workers.md`. Give the prompt flag its brief directly. Agy rejects a flag in that position.

### Gotchas

Keep the `## Gotchas` heading in every skill, even when empty. Put only operational guidance under it. Keep maintenance instructions here.

- Add a warning when the same input would cause a fresh session to repeat a verified failure. State when it applies, what to do and why. Leave isolated incidents and temporary conditions out.
- Prefer fixing the cause or adding a regression check. Remove a warning when its cause is gone or the skill already covers it. Preserve any unique constraint.
- When models change, retest model-specific advice on the original scenario before dropping it. Verify tool and platform limits separately.

### General Rules

- Every paragraph must justify its token cost in the context window.
- Text for flexible guidance, pseudocode for patterns, scripts for deterministic ops.
- Core instructions in `SKILL.md`, details in `references/`, code in `scripts/`.
- No auxiliary files (READMEs, changelogs) inside skill folders unless essential.
- `allowed-tools` in frontmatter — declare every tool the skill needs.
- **Subagents get no plugin base-dir at runtime** — inject reference content (e.g. a rubric) into the subagent's prompt; a relative path in an agent def won't resolve in the target repo.
- **A script this repo ships to consumers is verified from the versioned install directory a marketplace produces, never from the checkout** — an identity derived from the path passes in the checkout and breaks on every real install (`plugins/cache/<marketplace>/<plugin>/<version>/`).
- **A role boundary is one `## Role boundary` paragraph with its reason** — never a caps header or a `What NOT to Do` list. Current models take the register literally, and a prohibition list anchors toward the failures it names.
