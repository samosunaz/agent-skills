---
max_turns: 6
allowed_tools: [Skill, Read]
disallowed_tools: [Agent]
---

Tighten this incident update for the on-call team. Use plain English.

"Now that I’ve read yesterday’s incident report, I can tell you that several imports slowed down after the update to `sync-worker`. The report gives no count. Every slow import we checked did finish. A queue backlog could explain the slowdown, but we haven’t confirmed the cause. If an import is still marked `pending` after 30 minutes, an operator may retry it once. Nobody has tried that yet."
