# Antigravity workers

Select `--profile antigravity-only` on the skill in a live Google Antigravity session (`agy` CLI, Antigravity App/IDE, or Orca `--agent antigravity`). Persist the selection in run state (`.claude/run-policy/{run_id}.md`) and repeat it on every handoff and resume. Stop on a conflict, an incompatible `--medium`, missing evidence, or insufficient Gemini quota. Keep all approval gates, escalation limits, and the independent review. Never switch providers silently.

## Roles and evidence

Resolve every role from `model-routing.md` § Antigravity-only Cascade profile (Gemini 4). For the coordinator and each worker, verify the effective model and effort from the matching session or dispatch receipt. Check the workspace and permissions before releasing a phase. A requested model or a coarse agent tier alone cannot verify a route. Stop on missing evidence or drift.

## Native tool mapping & global custom agents

Plugin `agents/*.md` files use Claude Code frontmatter (`tools:` strings and `opus/sonnet/haiku` aliases), so Antigravity resolves native workers from `~/.gemini/config/agents/{codebase-explorer,cascade-planner,cascade-implementer,adversarial-reviewer}.md`. Verify `agy agent` lists them before dispatching.

- `Agent` → `invoke_subagent` (`workspace: "branch"` for isolated implementation).
- Map read-only lookup roles to `codebase-explorer` with the original scope. Keep independent review on `adversarial-reviewer`.
- `SendMessage` → `send_message` (for active subagents by `conversationId`).
- `AskUserQuestion` → `ask_question` (or numbered-text fallback headless).
- Parallel fan-out / scripted pipelines → `run_workflow`.
- Multi-worker Orca supervision → `orca agent launch --agent antigravity --model <id>` (always pass `--model` explicitly).

## Headless `agy -p` invariants (verified on `agy 1.5.30`)

```sh
# Fresh adversarial audit on frozen SHA (run from the isolated worktree)
agy --agent adversarial-reviewer \
  --model gemini-4-neon-xhigh \
  --mode=auto --sandbox \
  --add-dir <canonical-main-repo>/.git \
  -p="<brief>"
```

Keep `-p="<brief>"` as the final argument. Agy takes the argument after a standalone `-p` as the prompt and exits with an error when it is a flag (verified on `agy 1.6.4`). For a local syntax check, use a synthetic brief and append `--version`. `--help` can return success before checking argument order.

1. **Never pass `--mode=plan` with `agy -p`**: in headless mode it falls back to `request-review` and auto-denies `run_command`. Use `--agent cascade-planner --mode=auto --sandbox` instead.
2. **Never pass `--add-dir <main-repo>` to a worktree implementer**: it mounts the primary checkout and breaks write isolation. Only pass `--add-dir <main-repo>/.git` to a reviewer when `git diff` needs the common git dir.
3. **Pass canonical realpaths on macOS**: resolve symlinks (`/private/tmp/...`, never `/tmp/...`) or sandboxed `write_file` calls are denied as outside-workspace.
4. **Never combine `--json-schema` with a custom `--agent` declaring a restricted `tools:` list**: the tool allowlist filters out the internal `finish` tool. Request structured markdown or plain JSON in the prompt instead.

## Adapt the brief & metadata

Inline required contracts (`review-rubric.md`, `plan-templates.md`, `REVIEW.md`) because subagents have no plugin base-dir. Record `agent: antigravity` and exact runtime model IDs in `samuel:run` metadata and `worker:` lines (`github-operations.md` § Run metadata). Workers return pending artifacts. Only the coordinator may publish at an authorized gate. Freeze the SHA before audit, verify the executing audit ran the focused check in its sandbox, and never substitute the maker for the reviewer.
