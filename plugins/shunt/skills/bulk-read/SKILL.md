---
name: bulk-read
description: "Find an answer across large files, summarize a corpus with line citations, or recover from a Shunt read denial."
allowed-tools: Agent Grep Glob Read Bash(wc *)
---

# Bulk read

For a symbol, string, or edit, search and inspect the relevant lines directly. For a question spanning many files, consider a read-only worker if delegation is permitted and would keep unrelated text out of context. A denied read does not require delegation.

## Reading directly

The hook denies whole reads of text files over `SHUNT_MIN_LINES` (default 350) through `Read` or a bare `cat`, `less`, `more`, or `bat`. Use `offset` and `limit` or `sed -n` for a range. When every line matters, request the full range explicitly and check for truncation. Continue from the last complete line if needed.

The search hook blocks unbounded repository-wide content searches. Scope by path or file type, list matching files, or cap the results with `head_limit` or `rg -m`. Both hooks fail open on unrecognized input. `SHUNT_DISABLE=1` on the agent process disables both for the session.

## Optional delegation

See `../../reference/cross-client.md` for tool names and the worker contract. Codex workers are subject to the read gate too.

Give the worker the paths and a concrete question. Ask for a concise answer with `file:line` evidence and the continuation point for any partial read. Verify the relevant lines before editing or relying on an answer for a high-risk decision.

## Gotchas

- A silent gate can mean missing `jq`, binary input or a malformed request. Check the line count before assuming a file is small.
