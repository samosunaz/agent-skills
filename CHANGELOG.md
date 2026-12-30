# Changelog

## [6.0.0](https://github.com/samosunaz/agent-skills/compare/v5.6.0...v6.0.0) (2026-12-30)


### ⚠ BREAKING CHANGES

* **samuel:** /samuel:motion-brief, /samuel:kickoff,

### 🚀 Features

* **samuel:** retire five unused skills and prune stale routing references ([#148](https://github.com/samosunaz/agent-skills/issues/148)) ([14dd8e4](https://github.com/samosunaz/agent-skills/commit/14dd8e4f5899d241d04c3d3950ca527d3f3460e3))


### 🩹 Fixes

* **samuel:** preserve facts in tldr rewrites ([#149](https://github.com/samosunaz/agent-skills/issues/149)) ([d169c9b](https://github.com/samosunaz/agent-skills/commit/d169c9bc7d5567a9a76d6c829fc012c3a9fa606d))

## [5.6.0](https://github.com/samosunaz/agent-skills/compare/v5.5.1...v5.6.0) (2026-12-27)


### 🚀 Features

* **samuel:** resolve routine decisions and verify acceptance before close ([#143](https://github.com/samosunaz/agent-skills/issues/143)) ([09799ba](https://github.com/samosunaz/agent-skills/commit/09799ba48c28dcb1b77041f6407f703ebb5d20f3))


### 🩹 Fixes

* **samuel:** route Claude roles to the 5.6 models and scope TDD test runs ([#140](https://github.com/samosunaz/agent-skills/issues/140)) ([b1f7c05](https://github.com/samosunaz/agent-skills/commit/b1f7c05be20517bcaa6d2745454146fcb0e102c3))

## [5.5.1](https://github.com/samosunaz/agent-skills/compare/v5.5.0...v5.5.1) (2026-12-15)


### 🩹 Fixes

* **samuel:** route Astra roles to gpt-6.3-astra ([#138](https://github.com/samosunaz/agent-skills/issues/138)) ([057c805](https://github.com/samosunaz/agent-skills/commit/057c805e76fd381b03eb529cc7263cbe658076c4))

## [5.5.0](https://github.com/samosunaz/agent-skills/compare/v5.4.0...v5.5.0) (2026-12-15)


### 🚀 Features

* **samuel:** recover uploads and reuse GitHub reads ([#136](https://github.com/samosunaz/agent-skills/issues/136)) ([b9395cb](https://github.com/samosunaz/agent-skills/commit/b9395cbcbaf55a00fa70a09f5263dcdd40210aee))

## [5.4.0](https://github.com/samosunaz/agent-skills/compare/v5.3.0...v5.4.0) (2026-12-15)


### 🚀 Features

* **samuel,shunt:** extend attended autonomy and support direct bounded reads ([#134](https://github.com/samosunaz/agent-skills/issues/134)) ([391f921](https://github.com/samosunaz/agent-skills/commit/391f921adfebeb1d281edcf9f8ad63046464e320))
* **samuel,shunt:** subagent-aware shunt prompt and address-pr-comments --watch loop ([#127](https://github.com/samosunaz/agent-skills/issues/127)) ([c8f6648](https://github.com/samosunaz/agent-skills/commit/c8f664857e1405db64423fcc5e79d166f7210fd1))
* **samuel:** keep process records as indexed issue artifacts ([#132](https://github.com/samosunaz/agent-skills/issues/132)) ([9ac5ca3](https://github.com/samosunaz/agent-skills/commit/9ac5ca370114e4d2c0f3d03b66b5649c7828d6e2))
* **samuel:** keep process records on the issue ([#129](https://github.com/samosunaz/agent-skills/issues/129)) ([2daf9b6](https://github.com/samosunaz/agent-skills/commit/2daf9b697683abb6b234a465cd41e081ec0a33c8))


### 🩹 Fixes

* **samuel:** verify issue records without restricting documentation paths ([#130](https://github.com/samosunaz/agent-skills/issues/130)) ([9f3a87f](https://github.com/samosunaz/agent-skills/commit/9f3a87f36d22e796035a2b7dbd0f3649347a61f4))


### ♻️ Refactoring

* **samuel:** derive pipeline context from Git and the Issue ([#133](https://github.com/samosunaz/agent-skills/issues/133)) ([f1a51c9](https://github.com/samosunaz/agent-skills/commit/f1a51c92c466d90b114f8b4560d6fa7dace0022d))

## [5.3.0](https://github.com/samosunaz/agent-skills/compare/v5.2.1...v5.3.0) (2026-12-01)


### 🚀 Features

* **samuel:** link the start-task branch to its issue and resume it ([#122](https://github.com/samosunaz/agent-skills/issues/122)) ([115222d](https://github.com/samosunaz/agent-skills/commit/115222de13210dadd5b0ed0a4af8219be1422b9f)), closes [#115](https://github.com/samosunaz/agent-skills/issues/115)
* **samuel:** stamp agent metadata on issue bodies and delegated workers ([#119](https://github.com/samosunaz/agent-skills/issues/119)) ([d3f2edb](https://github.com/samosunaz/agent-skills/commit/d3f2edbe52209e1cd29713f6d691a30ba07e75bd)), closes [#118](https://github.com/samosunaz/agent-skills/issues/118)

## [5.2.1](https://github.com/samosunaz/agent-skills/compare/v5.2.0...v5.2.1) (2026-11-24)


### 🩹 Fixes

* **samuel:** polish scopes e2e by product; done and land refuse undeclared stacks ([#107](https://github.com/samosunaz/agent-skills/issues/107)) ([#111](https://github.com/samosunaz/agent-skills/issues/111)) ([8a4b2d0](https://github.com/samosunaz/agent-skills/commit/8a4b2d03cb40757635f7a1f74dd39295446882cc))
* **samuel:** predict a stacked child's conflicts against its base's squash ([#117](https://github.com/samosunaz/agent-skills/issues/117)) ([27eba2f](https://github.com/samosunaz/agent-skills/commit/27eba2f46b7fa8532f74c0522e35069b2095ce64))
* **samuel:** re-read PR state before pushing, write blockedBy with gh flags, report a failed label read ([#116](https://github.com/samosunaz/agent-skills/issues/116)) ([c04f6d7](https://github.com/samosunaz/agent-skills/commit/c04f6d7000a2c147c378c7ea45b6b055e93cf186))
* **samuel:** stamp run metadata on every artifact an agent posts ([#112](https://github.com/samosunaz/agent-skills/issues/112)) ([4e3d11c](https://github.com/samosunaz/agent-skills/commit/4e3d11cb07bac60f927a58331e3645b6cac7184e))


### 📄 Documentation

* close out the eval inventory and validation wording from [#103](https://github.com/samosunaz/agent-skills/issues/103) ([#109](https://github.com/samosunaz/agent-skills/issues/109)) ([4d54711](https://github.com/samosunaz/agent-skills/commit/4d54711801dfe1baec5e81ce7472ffccbb0e5151))

## [5.2.0](https://github.com/samosunaz/agent-skills/compare/v5.1.0...v5.2.0) (2026-11-21)


### 🚀 Features

* **samuel:** Codex-only routing profile for Cascade and IAAS ([#104](https://github.com/samosunaz/agent-skills/issues/104)) ([8de67ad](https://github.com/samosunaz/agent-skills/commit/8de67adca6c84d3509e35a59f85d080671e669f0))

## [5.1.0](https://github.com/samosunaz/agent-skills/compare/v5.0.0...v5.1.0) (2026-11-13)


### 🚀 Features

* **nx-panel:** a live band above the prompt for Nx runs ([#101](https://github.com/samosunaz/agent-skills/issues/101)) ([73052aa](https://github.com/samosunaz/agent-skills/commit/73052aa870990ebaea9feb6fb20995f0b42960ed))

## [5.0.0](https://github.com/samosunaz/agent-skills/compare/v4.17.1...v5.0.0) (2026-11-11)


### ⚠ BREAKING CHANGES

* /samuel:team-orchestrate, /samuel:codebase-documentation, /samuel:refine-plan, /samuel:progress, /samuel:retro and /shunt:code-write no longer exist, and task-context files no longer accept `phase: research`.

### 🚀 Features

* retire six superseded skills and the code-writer agent ([#97](https://github.com/samosunaz/agent-skills/issues/97)) ([aaf4a60](https://github.com/samosunaz/agent-skills/commit/aaf4a60beb971a19f0ad9e45c67369cbd3d94596))
* **samuel:** route file location to Haiku 5.5 and keep Fable 5.2 on demand ([#95](https://github.com/samosunaz/agent-skills/issues/95)) ([0a4958b](https://github.com/samosunaz/agent-skills/commit/0a4958b1917a386786f22a1350609068c45b7ffa))


### 🩹 Fixes

* **samuel:** adapt skill instructions to the Fable 5.2 prompting guidance ([#96](https://github.com/samosunaz/agent-skills/issues/96)) ([86d7541](https://github.com/samosunaz/agent-skills/commit/86d754172cdfd19fd5966371972cded0a75983a0))
* **samuel:** describe the scan permission as the deny list it runs behind ([#99](https://github.com/samosunaz/agent-skills/issues/99)) ([0c986b4](https://github.com/samosunaz/agent-skills/commit/0c986b489f46a42177ae03283ddc0c8e003678a8))


### ♻️ Refactoring

* **samuel:** give each repeated rule a single owner ([#98](https://github.com/samosunaz/agent-skills/issues/98)) ([63f85b1](https://github.com/samosunaz/agent-skills/commit/63f85b188b36bf5fb9656a20cce48da74c928134))

## [4.17.1](https://github.com/samosunaz/agent-skills/compare/v4.17.0...v4.17.1) (2026-10-26)


### 📄 Documentation

* **samuel:** calibrate model routing and effort by role ([#93](https://github.com/samosunaz/agent-skills/issues/93)) ([ccf47ee](https://github.com/samosunaz/agent-skills/commit/ccf47ee969931a9aaf2515f25d42f9ce06f2a6ec))

## [4.17.0](https://github.com/samosunaz/agent-skills/compare/v4.16.3...v4.17.0) (2026-10-16)


### 🚀 Features

* **scripts:** add session-bench to measure the human side of coordinator sessions ([#91](https://github.com/samosunaz/agent-skills/issues/91)) ([1d35c97](https://github.com/samosunaz/agent-skills/commit/1d35c973755f09bb88a13e4a27de16384413342d))


### 🩹 Fixes

* **samuel:** least code in the implement step, the IAAS Phase 1 DoD and hand-written briefs ([#92](https://github.com/samosunaz/agent-skills/issues/92)) ([f5265c8](https://github.com/samosunaz/agent-skills/commit/f5265c813d75839a3bbb6edd01a79e1823c48f25))


### 📄 Documentation

* **orca:** adopt the 1.4.221 tui-idle blocked verdict and the worker_done fixes ([#89](https://github.com/samosunaz/agent-skills/issues/89)) ([e4b46dc](https://github.com/samosunaz/agent-skills/commit/e4b46dc852cbb40768f71be38bf8916e92e954e5)), closes [#88](https://github.com/samosunaz/agent-skills/issues/88)

## [4.16.3](https://github.com/samosunaz/agent-skills/compare/v4.16.2...v4.16.3) (2026-10-05)


### 🩹 Fixes

* **samuel:** ship the PreCompact handoff hook with the plugin and resolve the item's task-context ([#86](https://github.com/samosunaz/agent-skills/issues/86)) ([5da2471](https://github.com/samosunaz/agent-skills/commit/5da2471f434446e3157989e575a14db99692e24b))

## [4.16.2](https://github.com/samosunaz/agent-skills/compare/v4.16.1...v4.16.2) (2026-10-05)


### 🩹 Fixes

* **conductor:** read the run outcome from the last result line ([#83](https://github.com/samosunaz/agent-skills/issues/83)) ([cb305d4](https://github.com/samosunaz/agent-skills/commit/cb305d4310d3a2d04215db0fb0d5e3e9f490a55f))
* **iaas:** launch each Claude phase as one backgrounded claude -p and read it from its own log ([#84](https://github.com/samosunaz/agent-skills/issues/84)) ([00ac742](https://github.com/samosunaz/agent-skills/commit/00ac742bb83a689b1dece34e3ed178877f3ece01))

## [4.16.1](https://github.com/samosunaz/agent-skills/compare/v4.16.0...v4.16.1) (2026-10-04)


### 🩹 Fixes

* **coordinate:** the Bound run probe falls back to NO_RUN, and a pure subscription omits message ([#81](https://github.com/samosunaz/agent-skills/issues/81)) ([31bd029](https://github.com/samosunaz/agent-skills/commit/31bd029b581704951eabe6b2e3579a67f084a8b9))

## [4.16.0](https://github.com/samosunaz/agent-skills/compare/v4.15.0...v4.16.0) (2026-10-04)


### 🚀 Features

* **waves:** follow claude-variant workers through idle notices instead of a log poll ([#79](https://github.com/samosunaz/agent-skills/issues/79)) ([aef0660](https://github.com/samosunaz/agent-skills/commit/aef0660d66656f50e1f902e2cb6c9c167ba80749))

## [4.15.0](https://github.com/samosunaz/agent-skills/compare/v4.14.0...v4.15.0) (2026-10-04)


### 🚀 Features

* **coordinate:** launch Claude workers with an argv brief and supervise them through idle notices ([#76](https://github.com/samosunaz/agent-skills/issues/76)) ([198b471](https://github.com/samosunaz/agent-skills/commit/198b4716aad231cf158e0c5f940618c47568ada6))

## [4.14.0](https://github.com/samosunaz/agent-skills/compare/v4.13.0...v4.14.0) (2026-10-01)


### 🚀 Features

* **samuel:** biz-tldr retells a technical text as a business flow, its risks and the owner's decisions ([#62](https://github.com/samosunaz/agent-skills/issues/62)) ([5a69a4f](https://github.com/samosunaz/agent-skills/commit/5a69a4f16710893b4cdafd3eecc8a8cc5f8bac59))
* **samuel:** cascade fold briefs name one fix, the second audit follows what the diff touches, and long PR chains split ([#61](https://github.com/samosunaz/agent-skills/issues/61)) ([a42c2c2](https://github.com/samosunaz/agent-skills/commit/a42c2c2b9c687f77314e2e5ad9c1dd98ad493f72))
* **samuel:** every finding outside an item's criteria gets a FOLD, FILE or DROP verdict ([#58](https://github.com/samosunaz/agent-skills/issues/58)) ([f0caf79](https://github.com/samosunaz/agent-skills/commit/f0caf790d72c8d3a81df0c7a105fef64416bbc25))


### 🩹 Fixes

* **samuel:** agents own their model and effort, and unattended runs survive Opus 5.5 turn endings ([#60](https://github.com/samosunaz/agent-skills/issues/60)) ([6404f9e](https://github.com/samosunaz/agent-skills/commit/6404f9e9e93ef8ea5efc01b8cd1cc09c8922b76e))

## [4.13.0](https://github.com/samosunaz/agent-skills/compare/v4.12.0...v4.13.0) (2026-09-21)


### 🚀 Features

* **samuel:** every run closes with a land dry-run, and land names stale drafts ([#56](https://github.com/samosunaz/agent-skills/issues/56)) ([41920e4](https://github.com/samosunaz/agent-skills/commit/41920e49016f080fde2504c105dbdf4e4b18dc46))

## [4.12.0](https://github.com/samosunaz/agent-skills/compare/v4.11.0...v4.12.0) (2026-09-20)


### 🚀 Features

* **samuel:** five usage-audit skills, and IAAS routing measured on a matched model run ([#55](https://github.com/samosunaz/agent-skills/issues/55)) ([4ba52f5](https://github.com/samosunaz/agent-skills/commit/4ba52f575eacc5bf6f075f45165e41e28387ab18))
* **samuel:** stamp run metadata on every posted artifact ([#48](https://github.com/samosunaz/agent-skills/issues/48)) ([fd6a309](https://github.com/samosunaz/agent-skills/commit/fd6a309c5cb84ca109509d956a1bd3d94a624da9))
* **samuel:** stamp run metadata on every posted artifact ([#50](https://github.com/samosunaz/agent-skills/issues/50)) ([36f3b11](https://github.com/samosunaz/agent-skills/commit/36f3b1167936000b3d844a12a182ab9d080d17c9))


### 🩹 Fixes

* **waves:** bind an orchestration Run in P0 and offer the subagent engine when run-create is denied ([#52](https://github.com/samosunaz/agent-skills/issues/52)) ([d13927e](https://github.com/samosunaz/agent-skills/commit/d13927eb901c353c25614d6e76306018ed0c3f3e))


### 📄 Documentation

* **shunt:** two-platform delegation recipes and ADR 0008 ([#53](https://github.com/samosunaz/agent-skills/issues/53)) ([b8bd33b](https://github.com/samosunaz/agent-skills/commit/b8bd33bd08d9180b7fb2e4bf64d8cb244d7e17d6)), closes [#44](https://github.com/samosunaz/agent-skills/issues/44)

## [4.11.0](https://github.com/samosunaz/agent-skills/compare/v4.10.0...v4.11.0) (2026-09-18)


### 🚀 Features

* **samuel:** attach captures to the PR with gh --attach ([#47](https://github.com/samosunaz/agent-skills/issues/47)) ([be2daa9](https://github.com/samosunaz/agent-skills/commit/be2daa926dcf727de8e0db79d252681af46fc073))
* **shunt:** run the token-plane gate under Codex ([#45](https://github.com/samosunaz/agent-skills/issues/45)) ([33a6c09](https://github.com/samosunaz/agent-skills/commit/33a6c09b829c7ef297e15cb05b08e278b101096e))

## [4.10.0](https://github.com/samosunaz/agent-skills/compare/v4.9.0...v4.10.0) (2026-09-13)


### 🚀 Features

* **shunt:** token plane plugin + first plugin-eval suites ([#41](https://github.com/samosunaz/agent-skills/issues/41)) ([28c584e](https://github.com/samosunaz/agent-skills/commit/28c584e0c8b692b19bab8dd9040a1eba8a698e90))

## [4.9.0](https://github.com/samosunaz/agent-skills/compare/v4.8.0...v4.9.0) (2026-09-06)


### 🚀 Features

* **coordinate:** --via iaas opt-in — blind audit rounds over a draft PR ([#39](https://github.com/samosunaz/agent-skills/issues/39)) ([999bfc4](https://github.com/samosunaz/agent-skills/commit/999bfc4a4661d059a552524c33e149d737273123))
* **samuel:** interrogate is self-invoked at every close-out ([#35](https://github.com/samosunaz/agent-skills/issues/35)) ([5925143](https://github.com/samosunaz/agent-skills/commit/5925143dc39b94242f3e271a1c942ab67983ce13))
* **samuel:** task-context is one file per item, resolved from the branch ([#38](https://github.com/samosunaz/agent-skills/issues/38)) ([f152197](https://github.com/samosunaz/agent-skills/commit/f152197d887e82d19e4649abb7257bc89f0b2c0f))


### 🩹 Fixes

* **coordinate:** key per-run state by the Orca Run id; integrate outside shared checkouts ([#37](https://github.com/samosunaz/agent-skills/issues/37)) ([1487a5f](https://github.com/samosunaz/agent-skills/commit/1487a5f839d1fcd59aea787b2a1b6bf45d38c705))


### 📄 Documentation

* **coordinate:** gotchas from the first live run ([#40](https://github.com/samosunaz/agent-skills/issues/40)) ([8c37d28](https://github.com/samosunaz/agent-skills/commit/8c37d28ac21accc954e2faa4d701fde0d403b9c8))

## [4.8.0](https://github.com/samosunaz/agent-skills/compare/v4.7.0...v4.8.0) (2026-09-06)


### 🚀 Features

* **samuel:** interrogate — first-principles pass before calling work done ([#33](https://github.com/samosunaz/agent-skills/issues/33)) ([4d3ebed](https://github.com/samosunaz/agent-skills/commit/4d3ebeda029310cba9d3657e11831c1214f7e404))

## [4.7.0](https://github.com/samosunaz/agent-skills/compare/v4.6.0...v4.7.0) (2026-09-06)


### 🚀 Features

* **samuel:** coordinate skill and Orca substrate reference ([#29](https://github.com/samosunaz/agent-skills/issues/29)) ([cc0976b](https://github.com/samosunaz/agent-skills/commit/cc0976b8413c7e104a48e3b48e472ac58ef52f2a))


### 🩹 Fixes

* **coordinate:** Orca mail by default, conductor opt-in; state the model split ([#31](https://github.com/samosunaz/agent-skills/issues/31)) ([6c43332](https://github.com/samosunaz/agent-skills/commit/6c4333205b315607241419b8e2895732d596e2cd))


### 🧹 Miscellaneous Chores

* state former issue citations on their own terms ([#32](https://github.com/samosunaz/agent-skills/issues/32)) ([a3ae32c](https://github.com/samosunaz/agent-skills/commit/a3ae32cee79a688d99a6d6a7688abd601ed5bc63))

## [4.6.0](https://github.com/samosunaz/agent-skills/compare/v4.5.1...v4.6.0) (2026-09-05)


### 🚀 Features

* **samuel:** close the ack gaps the autonomy review found ([#25](https://github.com/samosunaz/agent-skills/issues/25)) ([343698f](https://github.com/samosunaz/agent-skills/commit/343698f27c3a2aca155845cad625a1d29f9b78fa))
* **samuel:** direct lane — an S with no behaviour change skips plan, worker and audit loop ([#27](https://github.com/samosunaz/agent-skills/issues/27)) ([cd4f99f](https://github.com/samosunaz/agent-skills/commit/cd4f99fd8f228dddc660e506be8b1e97f6354ae2))

## [4.5.1](https://github.com/samosunaz/agent-skills/compare/v4.5.0...v4.5.1) (2026-09-05)


### ♻️ Refactoring

* **samuel:** retire Claude 4-era prompt cruft from the sub-agent roster ([#23](https://github.com/samosunaz/agent-skills/issues/23)) ([5906e8e](https://github.com/samosunaz/agent-skills/commit/5906e8e69a2157f3c4b5541ad303b69fd5dfb249))

## [4.5.0](https://github.com/samosunaz/agent-skills/compare/v4.4.0...v4.5.0) (2026-08-30)


### 🚀 Features

* **samuel:** add IAAS, a convergent audit loop over one item ([#20](https://github.com/samosunaz/agent-skills/issues/20)) ([b696bb0](https://github.com/samosunaz/agent-skills/commit/b696bb0cff7c875a88c2e548057e54a281c16962))

## [4.4.0](https://github.com/samosunaz/agent-skills/compare/v4.3.0...v4.4.0) (2026-08-30)


### 🚀 Features

* **samuel:** add the solution-fit axis to the review rubric ([#14](https://github.com/samosunaz/agent-skills/issues/14)) ([6c8d3c2](https://github.com/samosunaz/agent-skills/commit/6c8d3c2f8e4bf531b4883a0e62f90cc14fb072a8))
* **samuel:** decide where tests go via human-agreed testing seams ([#17](https://github.com/samosunaz/agent-skills/issues/17)) ([27e5842](https://github.com/samosunaz/agent-skills/commit/27e5842556a42f6f2d1d2d22232b80a7298dba4b))
* **samuel:** declare the binaries injected context commands run ([#15](https://github.com/samosunaz/agent-skills/issues/15)) ([045d9ce](https://github.com/samosunaz/agent-skills/commit/045d9ced1fa331e169f6b91459ff004f0be338ac))
* **samuel:** match the pickup worktree to its host environment ([#16](https://github.com/samosunaz/agent-skills/issues/16)) ([e3b05cc](https://github.com/samosunaz/agent-skills/commit/e3b05ccf26d7a37508b72038be5d9cb1a65d0782))
* **samuel:** scope a repeat review to what changed and derive its event ([#18](https://github.com/samosunaz/agent-skills/issues/18)) ([82384c4](https://github.com/samosunaz/agent-skills/commit/82384c4e6647fff0138bb93363791762b62c4821))


### 🩹 Fixes

* **samuel:** correct the permission barrier an unattended run needs ([#19](https://github.com/samosunaz/agent-skills/issues/19)) ([b4c65e3](https://github.com/samosunaz/agent-skills/commit/b4c65e344a8cebe17d47b50afe1c01e08537a6de))
* stop the pre-commit gate from failing on the symlinked manifest ([#12](https://github.com/samosunaz/agent-skills/issues/12)) ([c34dfef](https://github.com/samosunaz/agent-skills/commit/c34dfef8f89b7fc3df641983dbe2d0fd24fb5402))

## [4.3.0](https://github.com/samosunaz/agent-skills/compare/v4.2.0...v4.3.0) (2026-08-09)


### 🚀 Features

* **samuel:** teach the pipeline to sign the gate instead of re-running it ([#9](https://github.com/samosunaz/agent-skills/issues/9)) ([f78ac60](https://github.com/samosunaz/agent-skills/commit/f78ac609d7ba7e9c304da788cc6e7d79c5c794b7))

## [4.2.0](https://github.com/samosunaz/agent-skills/compare/v4.1.0...v4.2.0) (2026-08-09)


### 🚀 Features

* adopt cross-session messaging as the pipeline's interrupt channel ([#7](https://github.com/samosunaz/agent-skills/issues/7)) ([ce1a123](https://github.com/samosunaz/agent-skills/commit/ce1a1235e89ea3abd5999ad30a51b997d1990b9f))

## [4.1.0](https://github.com/samosunaz/agent-skills/compare/v4.0.0...v4.1.0) (2026-08-07)


### 🚀 Features

* **skills:** add tldr, the prose standard, and wire the TL;DR block to it ([#5](https://github.com/samosunaz/agent-skills/issues/5)) ([3de5856](https://github.com/samosunaz/agent-skills/commit/3de58562bfcdddcc03b1bfe1a4af812ab8185df3))

## [4.0.0](https://github.com/samosunaz/agent-skills/compare/v3.11.1...v4.0.0) (2026-08-07)


### ⚠ BREAKING CHANGES

* **plugins:** skills moved from plugins/samuel/skills/<group>/<name>/ to plugins/samuel/skills/<name>/. Any external path reference breaks; skill invocation does not.

### 🚀 Features

* **plugins:** conform to Agent Plugins 1.0.0 ([bbea2bb](https://github.com/samosunaz/agent-skills/commit/bbea2bbb9edf34df3a704b6ca500ca06187cc3f7))


### 📄 Documentation

* describe the flat skill layout and the portable manifest ([5a0e5c6](https://github.com/samosunaz/agent-skills/commit/5a0e5c6684ca4d301c09c17ab12aef6b425f9c63))
* **readme:** add version badges and drop the personalized framing ([#4](https://github.com/samosunaz/agent-skills/issues/4)) ([f1ff3ed](https://github.com/samosunaz/agent-skills/commit/f1ff3edb64a6f433928d907be1f559422abf77df))
* translate the diagram vocabulary and the last domain nouns ([d1333f2](https://github.com/samosunaz/agent-skills/commit/d1333f2cd8db6b507a94426444dc85fd94a15fba))


### ☁️ Continuous Integration

* gate Agent Plugins conformance in the pre-commit hook ([73ee363](https://github.com/samosunaz/agent-skills/commit/73ee363c795cba900f6a2556628e1a0f69c433f2))

## [3.11.1](https://github.com/samosunaz/agent-skills/compare/v3.11.0...v3.11.1) (2026-08-07)


### 📄 Documentation

* drop the author's first name from address-pr-comments ([f980901](https://github.com/samosunaz/agent-skills/commit/f980901932fbfea35278e7a912668465a012d936))
* finish the English pass — chips, dispositions, and the ROUTE prompt ([f220d43](https://github.com/samosunaz/agent-skills/commit/f220d43c15836a88ea7dfe8b8471a5619d64db9e))
* retire Backlog.md, link every skill from the README, and meet the Codex plugin schema ([6f3aea6](https://github.com/samosunaz/agent-skills/commit/6f3aea6cff2b472754335875714ac5b85ff2ab93))
* write the public registry in English end to end ([077eada](https://github.com/samosunaz/agent-skills/commit/077eada0028045fc19170389f158a3a5cc432f2a))


### ☁️ Continuous Integration

* allow release-please to be run manually ([e8dc536](https://github.com/samosunaz/agent-skills/commit/e8dc53648465f065616056e4cfdc519e64c453a0))

## 3.11.0 (2026-08-01)


### 🚀 Features

* **samuel:** add address-pr-comments — author side of the PR review gate

## 3.10.0 (2026-07-30)


### 🚀 Features

* **samuel:** optional Given/When/Then in plan manual validation

## 3.9.0 (2026-07-28)


### 🚀 Features

* add OpenAI Codex compatibility layer

## 3.8.0 (2026-07-28)


### 🚀 Features

* **samuel:** wave-prep — backlog to wave-set preparer, closes #52

## 3.7.0 (2026-07-28)


### 🚀 Features

* **samuel:** declare native blockedBy edges at plan and roadmap time

## 3.6.0 (2026-07-28)


### 🚀 Features

* **samuel:** waves — attended multi-issue wave coordinator over Orca

## 3.5.0 (2026-07-28)


### 🚀 Features

* **samuel:** attended-auto — a third autonomy level for soft checkpoints

## 3.4.0 (2026-07-27)


### 🧹 Miscellaneous Chores

* **samuel:** strip the inline gloss when reading .claude/samuel.md
* **samuel:** verify the item is open before composing Closes #N

## 3.3.0 (2026-07-27)


### 🚀 Features

* **conductor:** account for cost and outcome per run, report it, and scan in the gate, closes #25
* mirror upstream delta — interaction tools, mermaid standard, promo marker, close seams
* **samuel:** add promo:bip — the building-in-public marker
* **samuel:** open every Issue and PR with a human TL;DR block


## 3.2.0 (2026-07-16)


### 🚀 Features

* **samuel:** mirror upstream delta — enumeration IDs, SHA permalinks, blast radius

## 3.1.0 (2026-07-13)


### 🚀 Features

* **samuel:** add create-review-md — REVIEW.md generator

## 3.0.0 (2026-07-13)


### ⚠ BREAKING CHANGES

* **samuel:** the backlog tracker backend is no longer supported; repos with `tracker: backlog` in .claude/samuel.md must migrate their items to GitHub Issues.

### 🚀 Features

* **samuel:** mirror upstream delta — single tracker, unknowns seams, REVIEW.md canon

## 2.5.0 (2026-07-13)


### 🚀 Features

* **samuel:** require e2e tier decision at plan time


## 2.4.0 (2026-07-06)


### 🚀 Features

* **contract:** add api-request and api-contract skills

## 2.3.0 (2026-07-03)


### 🚀 Features

* add design skill

## 2.2.0 (2026-06-16)


### 🚀 Features

* **conductor:** automatic trigger (heartbeat) for the autonomous pipeline loop

## 2.1.0 (2026-06-15)


### 🚀 Features

* **validate:** independent adversarial reviewer (maker/checker gate)

## 2.0.0 (2026-06-15)


### ⚠ BREAKING CHANGES

* GitHub Issues is the new default source of truth. The state contract gains tracker/repo/item, feature_dir moves to docs/features/<slug>/, and the journal/validation become committed files in both trackers. Pin the backend per repo in .claude/samuel.md.

### 🚀 Features

* samuel v2, GitHub-native dual-tracker pipeline

## 1.3.0 (2026-06-14)


### 🚀 Features

* initial commit — personal agent skills registry
* **skills:** add /samuel:conductor for autonomous /goal pipeline runs
* **skills:** add /samuel:spec and /samuel:analyze pipeline skills
* **skills:** add feature-dossier for living product capability docs
* **skills:** add implementation-notes journal to implement & validate
* **skills:** add optional constitution governance skills
* **skills:** add team-orchestrate skill for multi-session agent teams
* **skills:** adopt team's backlog-aware methodology
* **skills:** port backlog 1.45.1 ops to English + add task-context & journal refs
* **skills:** thread feature dir + pipeline phase through existing skills


### 🩹 Fixes

* **skills:** correct broken backlog-operations reference paths
* **skills:** replace shell expansion in inline commands with $-free awk


### 📄 Documentation

* add README with installation, pipeline, and skill catalog
* add README with installation, pipeline, and skill catalog
* **claude:** document spec-driven pipeline, journal, and conductor
* **skills:** add Mermaid pipeline flow diagrams
* **skills:** translate skill prose to English, keep bilingual triggers


### ☁️ Continuous Integration

* configure release-please for automated versioning and releases
* configure release-please for automated versioning and releases


### 🧹 Miscellaneous Chores

* **samuel:** bump plugin to 1.1.0
* **samuel:** register meta skills and bump to 1.2.0
