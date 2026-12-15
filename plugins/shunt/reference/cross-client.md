# Shunt Across Clients

The token plane runs on **Claude Code** and on **Codex**. The two gate scripts are the same files on both; what differs is where the hooks file lives, what the tools are called, and how a worker is spawned. This spoke holds those facts once — `shunt:bulk-read` links here instead of restating them, because a fact written twice drifts.

## The two clients

| | Claude Code | Codex |
|---|---|---|
| Hook install | the plugin's own `hooks/hooks.json`, loaded when the plugin is installed | `<repo>/.codex/hooks.json`, written per repo by `scripts/install-codex.sh` — `codex-cli 0.154.0` reads a plugin's `hooks` field and runs no handler from it |
| Trust | none: a plugin handler runs as installed | each handler is **skipped in silence** until it is trusted once — approve it in the TUI, or pass `--dangerously-bypass-hook-trust`; `install-codex.sh --check` reports which state the repo is in |
| Hook tool names | `Read`, `Grep`, `Bash`, `Agent` | `Bash` for every shell-like tool, `apply_patch` (matcher aliases `Write`, `Edit`), `spawn_agent` (alias `Agent`). There is **no `Read` and no `Grep`** |
| Whole-file read (denied) | `Read` with no `offset`/`limit` | `cat`, `less`, `more`, `bat` through `Bash` |
| Bounded read (passes) | `Read` with `offset`/`limit` | `sed -n '<start>,<end>p'` |
| Optional worker | `Agent` with `shunt:bulk-reader` | `spawn_agent` when authorized by the session |
| Model | Plugin agent default | Active session routing |
| Search guidance | `SHUNT_CLIENT=claude` | `SHUNT_CLIENT=codex` |

## Bulk read

A worker is optional. Use the active session's delegation policy. If you delegate, give the worker a read-only question and the paths. Ask for line citations, missing evidence and the next line for a partial read.

Claude Code exempts `shunt:bulk-reader` by `agent_type`. On `codex-cli 0.154.0`, workers reported `agent_type: "default"` and remained gated. Include a bounded read such as `sed -n '1,120p'` in a Codex brief. When the full file matters, cover every range and check for clipped output.

## Gotchas

- Nothing in a Codex block may rely on `${CLAUDE_PLUGIN_ROOT}` or on a Claude-only frontmatter field (`allowed-tools`, `model`): Codex resolves neither.
- `install-codex.sh` writes only `<repo>/.codex/`. It never touches `~/.codex`, so trusting the handler stays the human's step.
