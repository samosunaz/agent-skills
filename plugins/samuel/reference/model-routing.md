# Model Routing & Token Economy

Personal model-routing policy. Load before selecting a model or effort for delegated work. The local entry point is `~/.claude/context/model-routing.md`.

These rules take precedence over project CLAUDE.md files (those govern code conventions, not model routing). Goal: reserve Claude capacity for high-judgment work; push mechanical volume to cheaper engines.

## Routing scores

Higher = better, on a 1–10 scale. These are coarse routing estimates informed by the sources below, not benchmark scores or measured probabilities. All capability scores are provisional until local task evaluations; a one-point difference is not a statistically established gap. Scores describe the model's demonstrated capability with sufficient effort, not every effort setting.

- **Cost preference** is personal policy: OpenAI allowance is generous and Claude capacity is scarce. It is not API price or measured subscription consumption. OpenAI models share a 9 until local quota measurements justify a distinction; Claude preferences retain the personal budget ordering.
- **Intelligence** estimates task complexity: 10 = the hardest technical projects, long unattended runs, and leading many workers; 9 = hardest open-ended work; 8 = complex implementation; 7 = scoped multi-step work; 6 = focused routine work. This is a routing rubric, not a universal intelligence ranking.
- **Taste** estimates original visual composition: 9 = strongest creative candidate in the reviewed evidence; 8 = strong alternative; 7 = eligible implementer with review; 5–6 = reference-constrained work. Evidence is mainly Code2Video-AA; it does not establish equivalent API-design, prose, or code-quality rankings. `unrated` means insufficient evidence, not poor quality.

| Model | Cost preference | Intelligence (estimated) | Visual taste (estimated) | Initial effort by role | Escalation | Default role |
|-------|-----------------|--------------------------|--------------------------|------------------------|------------|--------------|
| fable-5.2 | 3 | 10 | unrated | `high` for unattended runs, agentic work and review; `medium` for interactive sessions | `xhigh` only with a measured gain; `max` only to measure the ceiling | On demand only: the owner names it for a session or a run. Never the default of an agent, a worker or a pipeline phase |
| opus-5.6 | 4.5 | 9 | 9 | `medium`; `high` for the Pipeline roles that state it | `medium` → `high` → `xhigh`, the ceiling for delegated agents | Implementation, coordination, final review |
| gpt-6-astra | 9 | 9 | 8 | `high` for the escalation role | `xhigh`; `max` for the hardest unresolved work | GPT escalation for reasoning and design |
| sonnet-5.6 | 5 | 8 | 8 | `medium` when explicitly routed | `high`; then Opus at `medium` | Scoped implementation and polished deliverables |
| gpt-6.1-sol | 9 | 8 | 7 | `medium` implementation | `high` for harder implementation; `xhigh` for demanding deliverables; Astra for unresolved complexity | General GPT implementer |
| gpt-6.1-terra | 9 | 7 | unrated | `medium` | `xhigh` for a still-bounded coding problem; Sol/Astra if scope or ambiguity grows | Visual QA, application use, bounded fixes |
| haiku-5.5 | 8 | 6 | 6 | `medium`; `low` for file location and other explicitly routed mechanical work | Sonnet 5.6, or the main model, when a wrong answer would be expensive to spot | Retrieval subagents (locate, read logs, summarize), focused extraction, mechanical work |
| gpt-6-luna | 9 | 6 | 5 | `high`; `low` only for explicitly routed mechanical work | Sol for implementation; Terra for visual/application work | Focused extraction, transformations, repetitive work |

Effort columns are operating recommendations, not measured score mappings. The capability estimates describe model potential; a `medium` run does not inherit a `max` benchmark result. Start directly at the effort appropriate to the task; escalation is not a requirement to exhaust every intermediate level. Explicit role settings take precedence over the general Opus `medium` default; defined-agent contracts remain binding. Model/effort selection does not authorize additional delegation.

### Calibration basis

Sources retrieved 2026-10-26 unless marked; detailed limitations and weekly evidence are below.

- [Getting the most out of Opus 5.6](https://claude.dev/blog/getting-the-most-out-of-opus-5-6/) (Anthropic, retrieved 2026-12-21) recommends Opus 5.6 at `medium` as the starting point, for common features and bug fixes too, and says that efforts settled on with Opus 5.5 should be retested. It reports that 5.6 checks its own work more and that many tasks took longer. It prefers Fable 5.2 for leading a large team of agents and for days of unattended work. These are the vendor's runs, many of them five per arm; the capability scores above carry over from the 5.5 models and were not re-estimated.
- [Which Claude model should you build with?](https://claude.dev/blog/which-claude-model-should-you-build-with/) (Anthropic, retrieved 2026-11-09) recommends Opus 5.5 at `medium` as the starting point, Sonnet 5.5 for well-scoped work, Haiku 5.5 for high-volume work and retrieval subagents, and Fable 5.2 for the hardest technical work, when Opus at `high` falls short, and for long unattended runs. Its runs: on FrontierCode 2.0, Fable 5.2 `high` scored 45.3% against Opus 5.5 `max` at 45.5%, for about half the cost per task; on SWE-bench Pro, Opus 5.5 `medium` scored about 2.5 points below `high` at about 70% of its cost, `low` about 8 points below at about a third, and `xhigh` about 1.4 points above at 2.5×. These are the vendor's runs in its own harness; they set the routing order, not a local ranking.
- [Prompting Claude Fable 5.2](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-fable-5-2) (Anthropic, retrieved 2026-11-10) places most of the capability gain at `high`, names `high` for agentic work and long unattended runs and `medium` for interactive work, and reports that the model ends a turn early more often at `low` and `medium`. It is the vendor's testing, not a local run.
- [Vals Index v2.2](https://www.vals.ai/benchmarks/vals_index) reports Sonnet 70.85%, Opus 70.18%, Astra 65.02%, Sol 63.94%, Haiku 58.71%, and Luna 52.32%. These mixed-work results support capability bands; they do not by themselves order open-ended judgment or justify a particular effort setting.
- [Artificial Analysis on Terra](https://artificialanalysis.ai/articles/gpt-6-1-terra-pushes-the-cost-efficiency-frontier) reports Coding Agent Index v2.0 scores of Terra 48, Sol 54, and Luna 31. This supports separating scoped execution from broader implementation.
- [Code2Video-AA](https://artificialanalysis.ai/articles/code2video-aa) reports Opus 1536, Sonnet 1443, Astra 1427, Sol 1369, Haiku 1192, and Luna 1030 Elo. Claude Opus/Sonnet use `max with fallback`; the GPT rows use `max`. Sonnet and Astra are within noise. These results anchor the visual-taste bands without converting Elo arithmetically into a 1–10 score. Terra is not listed.
- [OpenAI model selection](https://developers.openai.com/api/docs/guides/model-selection) and [Anthropic Opus results](https://www.anthropic.com/claude-opus-5-5) support the role split; neither source proves `max` always beats `medium`.

## How to apply

- These are defaults, not limits. Standing permission to override: if a cheaper model's output doesn't meet the bar, rerun or redo the work with a smarter model without asking. Judge the output, not the price tag. Escalating costs less than shipping mediocre work.
- Cost is a tie-breaker only; for anything that ships, intelligence > taste > cost.
- Fable 5.2 runs on demand only: the owner names it for a session or for one run. No agent definition, worker row or pipeline phase routes to it by default, and an agent never escalates itself to it. When it is asked for, run it at `high` for unattended runs, agentic work and review, where it ends a turn early more often at lower effort; `medium` is for interactive sessions. Pin the effort, because Claude Code defaults Fable to `medium`.
- Opus 5.6 at `medium` is an authorized implementer for bounded work with an approved spec, file scope, and acceptance checks, including user-facing implementation that needs taste. Escalate unresolved design choices or difficult diagnosis to Opus 5.6 `high`, then `xhigh`. Codex remains the default for bulk mechanical volume.
- Escalation ladder when output falls short: (1) give the model a way to check its own work (a test, a build, a script that calls the endpoint); (2) raise effort one level; (3) move to the next model up, at a lower effort than the smaller model used. For a delegated agent the ladder ends at Opus 5.6 `xhigh`: when that falls short, report it and leave the move to Fable 5.2 to the owner.
- Work with an automatic outcome check (passing tests, a row count, a closed ticket) runs at `low` first and re-runs only the failures at `high`. In the vendor's SWE-bench Pro run, Opus 5.5 run that way passed about 97% of tasks at about $0.17 each, against 95.3% at $0.29 with every task at `high`.
- Judge cost per finished task, not price per token, and price the hardest tasks in a sample: they carry most of the spend.
- GPT routing through Codex: Sol `medium` for general implementation; Astra for the hardest reasoning/design; Terra for bounded visual/application work; Luna for focused repetitive transformations. Escalate effort or model when acceptance checks fail. These are role alternatives to Claude, not claims of equal performance or matched effort levels.
- Bulk/mechanical work (clear-spec implementation, migrations, data analysis, log crunching): Codex — effectively free for me. Caveat: my OpenAI quota CAN run out (it did until 2026-07-28) — if a Codex call fails on usage limits, don't retry or wait: fall back to sonnet subagents at effort low, and mention the quota state so I know.
- Original visual work needs visual taste ≥ 7 plus review against the brief: Opus, Sonnet 5.6, Astra, or Sol. Terra and lower-rated models may implement a supplied design or perform visual QA with explicit checks. For copy, API design, and code quality, use the task-specific implementation/review routes; the visual score is not evidence of competence in those domains.
- Reviews of plans/implementations: Opus 5.6 `high`. The adversarial audit that executes (the `iaas` Audit phase, the `cascade` reviewer, the `coordinate` independent review) runs on Opus 5.6 `xhigh`; optionally Codex as an extra independent perspective. A review lists only what would block the merge, each finding with file:line, why it is wrong, and how to show it fails.
- Broad read-only exploration (many files, unknown locations): subagents returning conclusions only. Reading a specific file to edit or quote it: read it directly. Never paste raw dumps into chat. Model: Haiku 5.5 through retrieval agents whose definitions declare it, including a user- or project-level agent named `Explore` with `model: haiku`, which overrides the built-in one (the built-in runs on the main model). Retrieval suits a small model because a wrong answer is cheap to spot; code edits and judgment calls stay on the main model, since a misread search sends it into the wrong file.
- Keep the main context lean; it matters more the bigger the main model is. On Opus 5.5 a turn's cache read costs about $0.03 at 150K tokens of context and about $0.004 at 20K.
- A lead with many cheaper workers pays only when the work exceeds one context window. In the vendor's run, an Opus 5.5 lead over up to 25 Sonnet 5.5 workers cost about a third less than Opus alone on a 22M-token defect search, at about the same score. For one chain of dependent steps, or work that fits one context, one agent wins.
- Not adopted as defaults: `opusplan` (it puts code edits on Sonnet, the reverse of this policy) and the advisor tool (the vendor's own pairing gained 1.7 points for 2.1× the cost, within run-to-run noise).
- Haiku 5.5 only where a wrong answer is cheap to spot: locating files, reading logs, extraction, summaries. Never for code edits or judgment calls; when in doubt prefer Codex or Sonnet.
- Token-hungry modalities (computer use, huge logs, long-document analysis): delegate to a cheaper engine and report conclusions back.

## Pipeline roles

Default model, effort and fallback for every role the pipeline skills dispatch (`iaas`, `cascade`, `coordinate`, `polish`). A skill that deviates from a row states the deviation and its reason in its own file. A run policy, routing table or brief that carries a model or effort is filled from this table when it is written.

| Role | Model | Effort | Fallback | Why |
|---|---|---|---|---|
| Coordinator · ratification · final read (`cascade`, `coordinate`) | the session itself — the strongest model the owner has | — | — | — |
| Planner (`cascade`) | opus-5.6 | high | — | — |
| Implement — size L, user-facing work, or an open design decision | opus-5.6 | high | — | the delegation default for any subagent that ships code |
| Implement — size S or M with a closed spec | gpt-5.6-luna, through the Codex runtime | high | opus-5.6 `high` | matched the reference on the one matched run at half the output tokens and no Claude quota (provisional, below) |
| Implement — frontend / UI / copy (`coordinate`) | opus-5.6 (`claude`) | high | — | — |
| Implement — backend / architecture / debugging / tests (`coordinate`) | Codex, on the model configured in `~/.codex/config.toml` | high | — | — |
| **Audit**, **with execution** · independent review by a Claude worker | opus-5.6 | **xhigh** | — | the adversarial phase — the one whose misses cost a whole round |
| Independent review by a Codex worker (`coordinate`) | Codex, on the model configured in `~/.codex/config.toml` | xhigh | — | — |
| Second audit, read-only, round 1 | gpt-5.6-luna, through the Codex runtime | `high` in `cascade`; not stated for `iaas` | — | a different family: its misses did not overlap the primary's |
| Address | opus-5.6 | high | — | bounded work: the findings name what to change · not measured |
| Simplify | opus-5.6 | high | — | taste-sensitive, but scoped to the diff · not measured |

The rows name opus-5.6 since 2026-12-21; the evidence below was measured on opus-5 and not re-run. The efforts were chosen for earlier models and carry over until a calibration on opus-5.6 (§ Effort discipline).

Routing is overridable per run. Never silently drop a phase below opus-5.6 to save tokens; the audit
is where an under-powered model quietly returns "no findings" and looks identical to a clean pass.
The Codex rows need two things to hold: quota, and a sandbox that can run the project's tests from
the worktree — a build tool whose lock lives in the main checkout denies a worktree-scoped sandbox.
Check it with one focused test before the first dispatch; either one missing ⇒ that row falls back to
opus-5.6, **never** to a lower Claude tier.

**Evidence — provisional, one task.** One matched run: five implementers on the same medium fix, same
plan, same base, blind audit. opus-5 came back with no finding at all; gpt-5.6-luna with one Nit and
5 of 5 on the coordinator's adversarial suite, in 15k output tokens against opus-5's 30k, written
without being able to run a test; gpt-5.6-sol failed 1 of 5 (a source-order defect); sonnet-5 wrote
correct code, left two declared test seams unproven, used 43k tokens and broke one brief rule;
gpt-5.6-terra shipped an inert check. Then the same five frozen diffs went to six auditors against a
ground truth confirmed by execution: opus-5 **with** execution found 4 of 5 real defects, opus-5
**read-only** missed the ordering defect the executing instance found, gpt-5.6-luna read-only found 4
of 5 — a different four — and the union was 5 of 5. Nobody invented a Blocker or an Important on the
two clean diffs. Severity drifted between instances of the same model (one defect: Nit in one review,
Important in another), which is why convergence counts confirmed findings, not labels. Three more
matched tasks with the same result make these rows permanent; one contrary task reopens them.
sonnet-5 holds no implementer row and gpt-5.6-terra holds no row until each gets a fair run.

## Codex-only Cascade profile

Select `codex-only` explicitly in Cascade. Use these rows for the whole run, including IAAS rounds. Resolve the role before launch. A missing route, unavailable model, insufficient quota or unsupported effort stops the phase. Report the requested pair and the runtime evidence.

| Role | Model | Reasoning effort and selection |
|---|---|---|
| Coordinator (frame, ratify, final read and verdict), planner | `gpt-6.3-astra` | `high`. Escalate the decision to `xhigh` when two viable designs still conflict after checking the plan against the code. |
| Implement a closed plan | `gpt-6.2-sol` | `medium` for a small single-file change, `high` for multi-file work. |
| Implement original UI, rendering, large cross-layer work or an escalated implementation step | `gpt-6.3-astra` | `high`. This row takes precedence over plan closure. |
| Execute the primary audit | `gpt-6.3-astra` | `xhigh`, fresh context on the frozen SHA. |
| Second audit of write paths or persisted state | `gpt-6.2-sol` | `xhigh`, fresh context on the same SHA with independently chosen cases. Both auditors use OpenAI. |
| Address findings or simplify the diff | `gpt-6.2-sol` | `high`. |
| Visual QA against an approved reference | `gpt-6.1-terra` | `medium`. |
| Bounded extraction or mechanical work | `gpt-6-luna` | `low` for a direct extraction, `medium` when reconciling multiple supplied inputs. |

**Public evidence, retrieved 2026-11-21.** Artificial Analysis Coding Agent Index v2.1 scored Astra in Codex at 53 with both `xhigh` and `max`. Average time and API cost per task were 16.5 minutes and $3.20 at `xhigh`, 25.1 minutes and $5.12 at `max`. Claude Code with its default fallback scored 58 for Opus 5.5 `max` and Fable 5.2 `xhigh`. In OpenAI's FrontierCode 2.0 results, both at `max`, Sol finished within 0.5 points of Astra at about one fifth of its API cost. These results predate `gpt-6.3-astra`, which replaced `gpt-6.2-astra` in the Astra rows on 2026-12-15 without a calibration run of its own. Sol has no 6.3 release, so its rows stay on `gpt-6.2-sol`. Local acceptance at the selected efforts remains unmeasured. [Artificial Analysis comparison](https://artificialanalysis.ai/agents/coding-agents/comparisons/codex-vs-claude-code) · [OpenAI results](https://openai.com/index/introducing-gpt-6-2-astra-sol/)

**Local calibration.** Give each candidate the same issue, plan, base SHA, tools and acceptance checks. Record each dispatch's effective model and effort, acceptance result, elapsed time, reported token usage and API cost when available, plus retries and rework. Run blind audits on frozen diffs. Record executed findings and misses against the same verified defect set. Mark unavailable measurements explicitly.

## Antigravity-only Cascade profile (Gemini 4)

Select `--profile antigravity-only` explicitly in Antigravity. A quota failure stops the selected route. Use `antigravity-workers.md` for dispatch and evidence. Custom agent `.md` frontmatter supports only coarse tiers (`inherit`, `flash`, `pro`), so roles requiring exact effort (`xhigh`) or a second Gemini variant (`Carbon`) launch in a fresh context via `agy --model <id> -p="<brief>"` or `orca agent launch --agent antigravity --model <id>`.

| Role | Model | Effort & launch |
|---|---|---|
| Coordinator (frame, ratify, final read, verdict) | `gemini-4-neon-high` | `high` in the main session; escalate to `xhigh` only on unresolved design conflict. |
| Planner (fresh context, read-only) | `gemini-4-neon-high` | `high` via `cascade-planner` (`pro`) or `agy --agent cascade-planner --model gemini-4-neon-high --mode=auto --sandbox -p="<brief>"`. |
| Daily multi-file work (single session) | `gemini-pro-orchestrator-neon` | Planner `Neon (High)` + Executor `Hydrogen (High)` configured in `settings.json`. |
| Implement a closed plan (S/M) | `gemini-4-hydrogen-high` | `high` (`medium` for 1-file changes) in an isolated worktree (`workspace: "branch"` or `agy --agent cascade-implementer --mode=auto --sandbox -p="<brief>"` inside the worktree without `--add-dir <main-repo>`). |
| Implement original UI, large cross-layer work, or escalated step | `gemini-4-neon-high` | `high` in an isolated worktree. |
| Primary adversarial audit (with execution, fresh context) | `gemini-4-neon-xhigh` | `xhigh` via fresh `agy --agent adversarial-reviewer --model gemini-4-neon-xhigh --mode=auto --sandbox --add-dir <main-repo>/.git -p="<brief>"` on the frozen SHA. |
| Second independent audit (write paths / persisted state) | `gemini-4-carbon-high` | `high` via fresh `agy --agent adversarial-reviewer --model gemini-4-carbon-high --mode=auto --sandbox --add-dir <main-repo>/.git -p="<brief>"` on the same SHA. |
| Retrieval / codebase lookup / mechanical extraction | `gemini-4-hydrogen-low` | `low`/`medium` via `codebase-explorer` (`flash`) or `research` subagent. |

## GPT-6.1 Terra routing

Use `gpt-6.1-terra` through the Codex plugin when the task has explicit inputs, a bounded outcome, and an observable acceptance check. Its cost score reflects my OpenAI allowance; intelligence is provisionally estimated; visual taste remains unrated and neither has a local evaluation.

| Task | Route | Acceptance check |
|------|-------|------------------|
| Visual QA against a supplied reference; reproduce a UI bug | Terra, `medium` | Inspect the relevant states and report reproducible differences |
| Read images or documents and transfer data across applications | Terra, `medium` | Verify the saved records against the source |
| Scoped code fix with a known reproduction | Terra, `medium` | Reproduce the failure and run the relevant regression checks |
| Draft factual documentation or a PR description from supplied evidence | Terra, `medium` | Check claims against that evidence; apply the existing taste rule before shipping |
| Implementation from an approved spec | Sol `medium` through Codex; Opus 5.6 `medium` is also authorized | Project gates and acceptance criteria |
| Architecture, ambiguous debugging, final review, or original UI/API/copy design | Opus 5.6 `high`, `xhigh` for the hardest; Astra as the GPT alternative | Existing review and taste requirements |

Terra can check a UI against explicit criteria; visual comprehension does not establish design taste. Existing ad-hoc subagent defaults and defined-agent models still apply, with Opus 5.6 `medium` explicitly allowed for implementers and `xhigh` for the hardest work. This route selects a Codex model when delegation is otherwise authorized; it does not authorize extra agents or replace the configured default. If the plugin cannot select Terra, use the existing Codex route and disclose the model used.

Start at `medium`. Escalate a failed scoped task to the existing stronger-model route with its reproduction and evidence. Use local completion quality, elapsed time, and review/retry work to judge adoption; benchmark scores do not replace acceptance checks.

### Evidence boundary

Sources retrieved 2026-10-26:

- [OpenAI launch](https://openai.com/index/introducing-gpt-6-1-terra/): Terra scores 50.3% on Terminal-Bench 4.0 at max effort; Agents' Last Exam reports about 9x lower cost per task than Opus 5.5. The reported 3x speed advantage is against Astra and Sol, not Claude.
- [Sonnet 5.5](https://www.anthropic.com/claude-sonnet-5-5) and [Opus 5.5](https://www.anthropic.com/claude-opus-5-5): published Terminal-Bench 4.0 scores are 70.6% and 66.4%. Provider runs can differ in effort, harness, and fallback models; these scores support retaining stronger coding routes, not a universal ranking.
- [OpenAI model selection](https://developers.openai.com/api/docs/guides/model-selection): Terra is recommended for defined computer-use outcomes, supplied-material writing, and scoped code fixes. Local A/B results are required before treating routing estimates as validated for this workflow.

### Public benchmark update: 2026-10-20 through 2026-10-26

Sources retrieved 2026-10-26. Public results describe the evaluated model, effort, harness, and task set; they do not establish that higher effort always wins.

- [Artificial Analysis, Terra, Oct 26](https://artificialanalysis.ai/articles/gpt-6-1-terra-pushes-the-cost-efficiency-frontier): Coding Agent Index v2.0 scores Terra 48, Sol 54, and Luna 31. Terra `low`/`medium` are on the general intelligence cost frontier; `low`/`xhigh` are on the coding cost frontier. Keep `medium` as the initial operational route, not a claim that it is optimal for all coding.
- [Code2Video-AA, Oct 26](https://artificialanalysis.ai/articles/code2video-aa): Opus 5.5 `max with fallback` leads at 1536 Elo; Sonnet 5.5 scores 1443 and Astra 1427. The test uses 114 briefs, one-shot HTML/GSAP generation, and judge-based video comparisons. This supports the heavy creative route within that domain; Terra is not listed.
- [Vals Index v2.2, updated Oct 24](https://www.vals.ai/benchmarks/vals_index): Sonnet 5.5 scores 70.85%, Opus 5.5 70.18%. This mixed finance/coding/legal/tax index does not establish an Opus `medium` versus `max` ordering. An updated leaderboard date is not the execution date of every run.
- [Coding Agent Index v2.0 methodology](https://artificialanalysis.ai/methodology/coding-agents-benchmarking): equal weights for FrontierCode v1.1, Terminal-Bench 4.0, and SWE-Atlas-QnA-AA. Compare within v2.0 and the same agent configuration; v1.5 totals use different components. The live leaderboard was not accessible during this review, so its reported Opus ranking is not used here.
- Older supporting evidence, outside the weekly window: [Anthropic, Sep 22](https://www.anthropic.com/claude-opus-5-5) reports Opus 5.5 `medium` at 54.6% on FrontierCode and 52.5% on CursorBench. These vendor results support trying it as an implementer, not reducing all orchestration to `medium`. No new controlled `medium` versus `max` comparison was confirmed in the reviewed weekly sources.

## Effort discipline

- General session and ad-hoc subagent default: Opus 5.6 `medium`. Raise to `high` when the output falls short or the work holds an open design decision. Route retrieval to Haiku 5.5, and the hardest work to `xhigh` explicitly; these are role-specific exceptions to the default.
- Effort levels do not map across models: a level chosen for Opus 5.5 is a hypothesis on Opus 5.6. Retest it on the same frozen inputs before you keep it, lower it or raise it, and compare confirmed defects, elapsed time and cost. Use `low` for work you can check at a glance.
- The hardest delegated work goes to Opus 5.6 `xhigh`, the ceiling for agents; headless runs that require sustained judgment start there, pinned. Duration alone does not justify it. `max` measures a model's ceiling; it is not a routing level. Fable 5.2 is on demand (§ How to apply).
- Pin effort explicitly for implementers and headless launches. Ensure the runtime applies the requested setting rather than silently inheriting the coordinator's effort; preserve defined-agent contracts unless their instructions authorize a role override.
- Choose model and effort at session start; to escalate one question, use a subagent instead of `/model` or `/effort`. The prompt cache belongs to the model that wrote it, so the first turn on a new model pays the cache write on the whole conversation, and a move down a tier, or any move off Fable 5.2, also drops the earlier thinking. When a switch is needed, make it at a natural break: `/compact` first, or a fresh session from a written plan.
- Effort low only for workers Sam explicitly routes to cheaper engines for mechanical stages.

## Mechanics (my setup)

- Codex (model set in `~/.codex/config.toml`) runs through the **Codex plugin — ALWAYS prefer it over the raw `codex` CLI** (`codex exec` bypasses the plugin's job tracking, background runs, resumable threads, and structured review output; the plugin's own runtime contract forbids hand-rolled CLI strings). Routes: `codex:codex-rescue` agent (or `/codex:rescue`) for delegated implementation/diagnosis/research — covers investigation too; defaults to write-capable, so say "read-only" explicitly for advisory/diagnosis passes; supports `--background`, `--resume`/`--fresh` for thread continuity. `/codex:review` and `/codex:adversarial-review` for independent reviews — user-invoked only (`disable-model-invocation`); Claude suggests them, Sam fires them. `/codex:status` · `/codex:result` · `/codex:cancel` for job control; `/codex:transfer` hands the whole Claude session to a resumable Codex thread. Raw `codex exec` = last resort only if the plugin runtime is broken.
- Advisor / second opinion at decision points: FIRST check whether Codex is available and has the needed context; consult via the `codex:codex-rescue` agent with an explicit read-only advisory prompt. Fallback: an Opus 5.6 review worker at `high`, or `xhigh` for the hardest decisions, through an available authorized worker interface.
- Codex prompts must be self-contained: goal, constraints, relevant paths, acceptance criteria. Use the `codex:gpt-5-4-prompting` skill to shape them.
- Delegation transfers effort, not accountability: verify delegated output before reporting it done.
- Defined Claude agents own their model and effort in frontmatter; pass no `model` or `effort` when calling one, because a call-site value overrides the definition. Claude Code resolves a subagent's model in this order: the call's `model` (aliases `haiku`, `sonnet`, `opus`, `fable`), the definition's `model`, `CLAUDE_CODE_SUBAGENT_MODEL`, then the main model. The session effort does not carry over to a subagent on another model; set `effort` in its definition. Ad-hoc workers take `model` and `effort` on the Agent call.
- OpenCode Go: dropped 2026-10-17 (OpenCode Console breach, subscription canceled). Never route work to `opencode-go/*` or the `:go` profile.
