# SDD Onboarding Kit for coding agents

This kit installs a **Spec Driven Development (SDD)** harness in any repository you work on with a coding-agent harness: **Claude Code, OpenAI Codex CLI, Cursor, OpenCode, Google Antigravity** — or any other harness, with documented fallbacks.

It is not a global user configuration. It is a reusable template that produces a project-specific configuration: `AGENTS.md` (plus a `CLAUDE.md` import stub for Claude Code), the harness's `agents/` and `skills/` directories, optional hook wiring and MCP config, `specs/`, `tasks.json`, `history.md`, and the approval, check and validation scripts.

## Documentation

Full operational documentation lives in **[`DOCUMENTATION.html`](DOCUMENTATION.html)** (open it in a browser). The documentation is layered:

- `README.md` — quick start, purpose, installation, default safety model (this file);
- `DOCUMENTATION.html` — full operational documentation;
- `reference/` — deeper theory and policy material;
- `skills/` — reusable procedural instructions (installed into the harness's skills directory);
- `agents/` — role-specific agents (installed into the harness's agents directory, in its format).

**English is canonical for all reusable kit files.** Generated project-specific artifacts (specs, decisions, history) may use the target project's preferred language; see the language policy in `DOCUMENTATION.html`.

The kit is designed to protect the agent's context window: generated `AGENTS.md` files stay short and link out, long procedures live in skills, and durable knowledge lives in versioned artifacts instead of chat history. See [`reference/context-economy.md`](reference/context-economy.md).

Onboarding also generates a concise **project map** (default `<harness-dir>/context/project-map.md`): directory tree, entrypoints, commands, and protected areas — so the agent knows where things live without loading many files.

## Works with every harness

The kit's files use the Claude Code layout (`.claude/`) as the *reference layout*, and [`reference/harness-primitives.md`](reference/harness-primitives.md) maps every concept to each harness:

| Concept | Claude Code | Codex CLI | Cursor | OpenCode | Antigravity |
| --- | --- | --- | --- | --- | --- |
| Instruction file | `AGENTS.md` via a `CLAUDE.md` `@AGENTS.md` stub | `AGENTS.md` | `AGENTS.md` | `AGENTS.md` | `AGENTS.md` |
| Skills (`SKILL.md`, same format everywhere) | `.claude/skills/` | `.agents/skills/` | `.cursor/skills/` | `.opencode/skills/` | `.agents/skills/` |
| Subagents | `.claude/agents/*.md` | `.codex/agents/*.toml` | `.cursor/agents/*.md` | `.opencode/agents/*.md` | `.agents/agents/*.md` |
| Hooks | `.claude/settings.json` | `.codex/hooks.json` | `.cursor/hooks.json` | JS plugin → same scripts | `.agents/hooks.json` |
| MCP config | `.mcp.json` | `.codex/config.toml` | `.cursor/mcp.json` | `opencode.json` | `.agents/mcp_config.json` |

The SDD workflow, artifacts and rules are identical everywhere; only the packaging changes. Onboarding asks which harness(es) the project uses (`questions.md` §0) and installs accordingly. Where a harness lacks a concept, the kit falls back gracefully: subagents become roles the main conversation plays, skills are read on demand, hooks stay instruction-level. The hook scripts themselves are harness-neutral (one adapter block reads every harness's payload), and a project can be shared by several harnesses at once — `AGENTS.md`, specs, tasks, history and decisions are common to all of them.

## What SDD does

When the harness is installed, the agent works like this:

1. The developer selects or describes a task.
2. The agent creates a spec (requirements, design, implementation tasks) and its acceptance tests before touching any code.
3. The developer reviews and approves the spec. The approval is a record that only the developer can create.
4. The agent implements only against the approved spec, without changing it or its tests.
5. `scripts/check.sh` runs: the approval still matches the spec, the changes stay in scope, and the project's tests pass.
6. The agent reviews traceability between requirements, design, tasks, code and tests.
7. When the change affects documentation, a documenter updates the affected docs after review — a task is not complete while required documentation is stale.
8. The task is marked done or returned for correction.

## Enforcement

The rules don't depend on the agent remembering them:

- **Approval is a file.** The developer types `approve <slug>` in the chat and confirms with a one-time code, or runs `scripts/approve.sh <slug>`. Either one writes `specs/<slug>/approval.json`, with hashes of the spec and its acceptance tests, and the files the task may change. If the spec changes afterwards, it needs a new approval.
- **One check.** `scripts/check.sh` verifies approvals, scope, traceability and tests. The same script runs when the agent stops (optional hook) and on every pull request (optional CI job).
- **Protected files.** `scripts/protected-paths.txt` lists the files that decide what passes, such as the check itself. The agent gets deny rules for them, and CODEOWNERS sends their changes to a person.

Hooks and deny rules guard against accidents, and they don't load in every harness or cloud session. The CI check, CODEOWNERS and the branch rules are the real boundary, so turn those on. See the `Enforcement` section in `DOCUMENTATION.html`.

## How to use this kit

Copy or add this folder to the project where you want to install SDD. For example:

```text
my-project/
└── sdd-onboarding-kit/
```

Then open your harness (Claude Code, Codex, Cursor, OpenCode, Antigravity) in `my-project/` and run:

```text
Read `sdd-onboarding-kit/instructions.md` and configure this repository to use Spec Driven Development with this harness. Ask me all necessary questions before making project-specific decisions.
```

The agent will confirm which harness(es) you use, inspect the repository, ask you the configuration questions from `questions.md`, and generate a complete project-specific SDD harness in the harness's own layout.

The scripts need bash, git and `jq` (on Windows, Git Bash or WSL). Install one kit per project: the installer stops if it finds the RDD (research) kit.

## What gets installed?

**Installed by default** (every onboarding):

- A short, project-specific `AGENTS.md` generated from the kit's template — read by every harness, links out, never duplicates skill bodies (plus a two-line `CLAUDE.md` import stub when Claude Code is used).
- `<harness-dir>/agents/`: leader, spec-author, implementer, reviewer, documenter — in the harness's agent format.
- `<harness-dir>/skills/sdd-workflow/`: the core SDD skill with workflow, state machine, review checklist, and markdown spec templates.
- `<harness-dir>/skills/sdd-update/` plus `<harness-dir>/sdd-kit-manifest.json`: the self-update mechanism — invoke the `sdd-update` skill in an installed project to pull in new kit versions (see `CHANGELOG.md`).
- `<harness-dir>/skills/bro/` and `<harness-dir>/skills/closing/`: session skills — `bro` re-explains the last answer, a file, a spec item or a term in plain language; `closing` checks that tasks, specs, decisions and memory reflect the session, writes a handoff so a fresh session can resume from the files alone, commits and pushes, and tells you when it is safe to close.
- A spec renderer that needs no runtime (`scripts/render-spec.sh`, plus `scripts/render-spec.ps1` for Windows): specs are written in markdown (the source of truth, cheap for the model to read and write) and rendered on demand into one interactive page per spec, `specs/<feature-slug>/spec.html`. On that page you accept, change, reject, answer or comment on each item and give an overall verdict, then save or copy `feedback.md`; tell the agent to read the feedback and it applies it to the markdown and re-renders. Rendered HTML and feedback files are gitignored.
- `specs/`, `tasks.json`, `history.md`, `decisions/answers.md`, and the project map.
- `scripts/approve.sh` and `scripts/check.sh`, plus `scripts/protected-paths.txt` with its CODEOWNERS lines and, where the harness supports them, deny rules (see [Enforcement](#enforcement)).
- Validation scripts adapted to the project, including a `jq`-free PowerShell port of the structure validator for Windows-primary teams.

**Optional — only with your explicit selection:**

- Any of the eleven skill packs (§14 of `questions.md`).
- Hooks — shipped as harness-neutral examples with per-harness wiring snippets, never enabled without approval.
- A CI job for GitHub Actions or GitLab CI that runs `scripts/check.sh all`, with a branch-protection checklist for a person to apply (recommended).
- MCPs — none configured by default; the browser-tester agent scopes Playwright to itself where the harness allows it.
- Decision-log files, git text templates, autonomy beyond read-only monitoring, paid deep-review modes.

Nothing in the kit phones home, stores credentials, or enables external access by itself — the default install is fully local.

## Staying up to date

To get notified of new kit versions, watch this repository's releases (**Watch → Custom → Releases** on GitHub). To update an installed project, invoke the `sdd-update` skill in it — the skill fetches the kit at the latest tag, refreshes unmodified assets mechanically, merges adapted files with your approval, and follows the migration notes in [`CHANGELOG.md`](CHANGELOG.md). After a model change, the same skill's instruction audit rereads `AGENTS.md` and the skills and proposes what to trim; it edits nothing without approval. Updates are per-repository: once one teammate merges the update, everyone else gets it with `git pull`.

## Key files

| File | Purpose |
|---|---|
| `instructions.md` | Step-by-step procedure the onboarding agent follows to install the harness (any harness) |
| `questions.md` | Project-specific decisions the agent must ask before writing files (§0: harness) |
| `agents/` | Subagent templates: leader, spec-author, implementer, reviewer, documenter |
| `skills/sdd-workflow/` | Full SDD workflow skill (copied to the harness's skills directory) |
| `skills/bro/`, `skills/closing/` | Session skills: plain-language re-explanation; end-of-session audit and handoff |
| `skills/optional/` | Optional skill packs, installed only when selected during onboarding |
| `hooks/` | Hook policy and contract, per-harness wiring snippets, and harness-neutral example hook scripts |
| `mcps/` | Criteria for deciding which MCPs to configure |
| `templates/` | File templates the agent adapts to the target project, including CI jobs, CODEOWNERS and cloud instructions |
| `specs/example-feature/` | Complete example spec: markdown sources plus rendered HTML (open the HTML in a browser) |
| `scripts/` | Base scripts: approval (`approve.sh`), checks (`check.sh`), a smoke test the installer runs to prove the enforcement works, spec renderer (POSIX sh and PowerShell, no runtime needed), structure/environment/test validation (bash, plus a `jq`-free PowerShell validator port for Windows) |
| `CHANGELOG.md` / `VERSION` | Kit version history with per-release migration notes, consumed by `/sdd-update` |
| `reference/` | SDD theory, harness engineering, the harness primitives mapping and policies |
| `output-project-structure.md` | Expected structure of the target project after onboarding |
| `usage-prompts.md` | Ready-to-use prompts for daily SDD use |
| `DOCUMENTATION.html` | Full documentation: installation, daily workflow, features (open in a browser) |

## Optional skills

Beyond the core skills (`sdd-workflow`, `sdd-update`, `bro`, `closing`), the kit ships eleven optional skill packs under [`skills/optional/`](skills/optional/README.md): `context-audit`, `project-map`, `run-and-verify`, `dependency-freshness`, `git-discipline`, `decision-log`, `documentation-update`, `failure-learning`, `ui-qa`, `spec-from-screenshot`, and `goblin-mode`. None is installed by default — onboarding asks which packs the project needs, and installed skills are listed in `AGENTS.md` by name only (their instructions load when invoked). All packs are advisory or permission-gated, except `goblin-mode`, which runs one task unattended (on a `pre-authorized` approval record the developer writes, feature branch + PR, never a merge) and is installed only when asked for by name. See the `Skill packs` section in `DOCUMENTATION.html`.

The `run-and-verify` pack is special: onboarding **generates a project-specific run/verify recipe** — the project's real dev-server/test/lint/typecheck/build commands, required services, environment variable names (never secret values), and how to verify UI or API behavior. Unknown commands are recorded as TODOs, never invented, and the reviewer validates implementations through this recipe. See the `Run and verify skill` section in `DOCUMENTATION.html`.

The kit also includes **freshness checks for external APIs and dependencies**: changes that touch external dependencies, SDKs, APIs, or framework configuration are verified against current documentation, with the evidence recorded in the spec, and the reviewer can block high-risk changes (auth, payments, migrations, cloud infrastructure, framework upgrades, security-sensitive code) that lack it. Purely internal changes are unaffected. See [`reference/dependency-freshness-policy.md`](reference/dependency-freshness-policy.md) and the `Dependency and API freshness` section in `DOCUMENTATION.html`.

## Failure learning

The optional `failure-learning` pack turns real mistakes (wrong assumptions, convention violations, repeated errors) into reusable lessons. The agent drafts a structured entry and **proposes** it; the developer chooses where it lives — project decision log (preferred), review/history only, or global memory. **The agent never writes global memory without explicit user approval of the exact entry text**, and never stores secrets or personal data in any memory layer. Every few weeks, its periodic pass turns repeated review findings and reverts into a test, a lint rule, a record-check rule or, if nothing else can catch them, one review line; the developer picks which. An optional advisory hook can suggest running the skill after repeated failures, but it never writes memory itself. See [`reference/memory-policy.md`](reference/memory-policy.md) and the `Memory policy` / `Failure learning` sections in `DOCUMENTATION.html`.

## Project memory and decision logs

Durable knowledge lives in versioned artifacts, not chat history. Onboarding always creates `decisions/answers.md` (the recorded onboarding answers); the optional `decision-log` pack adds `decisions/architecture-decisions.md`, `decisions/rejected-options.md`, and `decisions/workflow-decisions.md` — or uses the project's existing `docs/adr/`. When a spec or review settles something significant, the agent **proposes** an entry: trivial decisions are not logged, secrets never are, and nothing is written without approval. See the `Project memory and decision logs` section in `DOCUMENTATION.html`.

## Hooks

The kit ships example hooks under `hooks/examples/` (policy: [`hooks/hooks-policy.md`](hooks/hooks-policy.md)) that support the SDD workflow deterministically: blocking implementation before spec approval, running the check before the agent stops, approving a spec from the chat, validating spec files before status changes, suggesting targeted checks after edits, detecting spec drift against the approved task scope, pre-compact capture reminders, and failure-learning suggestions. **All hooks are optional and disabled by default** — they are examples until explicitly wired in the harness's hook file (`.claude/settings.json`, `.codex/hooks.json`, `.cursor/hooks.json`, `.agents/hooks.json`, or an OpenCode plugin), the scripts are harness-neutral, and every hook is classified (advisory / blocking / mutating / dangerous) in `hooks/hooks-policy.md`. One hook writes a project file: approval by word, which adds the approval record after the developer confirms with a one-time code. The kit ships no dangerous hooks. See the `Hooks` section in `DOCUMENTATION.html`.

## Optional browser testing

For projects with a browser UI, onboarding can install a **browser-tester subagent** with the Playwright MCP scoped to that agent alone where the harness supports per-agent MCPs (Claude Code): the MCP server is declared inline in the agent, so browser tools exist only while the agent runs and never load into the main conversation. Elsewhere it goes into the harness MCP config with the same usage rules. Specs gain optional UI acceptance criteria (routes, visual states, interaction flows, accessibility, responsive states), and the `ui-qa` skill routes verification through the agent. Non-UI projects are unaffected — nothing Playwright-related is installed by default, credentials are never stored, and production destructive actions are out of bounds. See [`mcps/playwright-policy.md`](mcps/playwright-policy.md) and the `Browser/UI testing with Playwright` section in `DOCUMENTATION.html`.

## CLIs and MCPs

The kit is **local-first**: it works fully with no external MCP and no external CLI. MCPs are optional and configured only on explicit approval. Where both could do a job, the kit prefers the narrower tool — a single permission-gated CLI call for one-off reads (PR metadata, deployment status), a scoped MCP for structured or repeated access — and any CLI command that mutates remote state requires explicit per-action permission. See [`reference/cli-vs-mcp-policy.md`](reference/cli-vs-mcp-policy.md) and the `CLI vs MCP` section in `DOCUMENTATION.html`.

## Screenshots as spec inputs

Screenshots, mockups, and other visual evidence are first-class inputs for UI work: the optional `spec-from-screenshot` pack turns them into structured spec material (image inventory with provenance, observed vs expected behavior, UI acceptance criteria), and reviews compare the implemented UI against the same images. Two rules apply throughout: screenshots are evidence, not automatically complete requirements, and the agent asks when the visual intent is ambiguous. See the `Screenshots and visual evidence` section in `DOCUMENTATION.html`.

## High-risk changes get deeper review

Some changes deserve more than the standard reviewer pass: security-sensitive code, auth, payments, database migrations, infrastructure, public APIs, large refactors, data-loss risks. For those, the kit recommends an escalation ladder — a security-focused pass, then independent adversarial reviewers, then (only if available and approved) paid deep-review modes. The project lists its high-risk paths in CODEOWNERS; a change there always needs an approved spec and the adversarial pass, however small. Deep review **supplements** the SDD reviewer, never replaces it, and the kit never assumes paid features are available. See [`reference/deep-review-policy.md`](reference/deep-review-policy.md) and the `Deep review policy` section in `DOCUMENTATION.html`.

## Git safety

Every mutating git action is permission-gated. The optional `git-discipline` pack adds the working rules — inspect `git status` first, never overwrite user changes, no commit/push unless asked, no force-push without documented approval, no PR merges unless instructed — plus commit-message, PR-description, and release-note templates that tie git text to SDD tasks (PR descriptions are generated from the reviewer's `review.md`). The skill supports the SDD workflow; it never bypasses it. See the `Git discipline` section in `DOCUMENTATION.html`.

## Autonomy is opt-in

Autonomous workflows (loops, goals, scheduled routines, background or headless runs) are **controlled execution, not blanket permission**. They are fine for monitoring CI, checking deployment status, and repeated read-only verification — always with explicit stop conditions — but they can never deploy, migrate, merge, push to protected branches, or mark a task `done`: SDD state transitions stay human-gated. The one recorded exception is the opt-in `goblin-mode` pack, scoped to a single explicitly invoked task on a feature branch. For cloud sessions, where hooks and deny rules may not load, onboarding can write instructions to paste into the cloud project. See [`reference/autonomy-policy.md`](reference/autonomy-policy.md) and the `Autonomy policy` section in `DOCUMENTATION.html`.

## Resumable work

Work survives interruptions because state lives in artifacts, not in chat: `tasks.json`, specs, reviews, decision logs, and `history.md` are the source of truth. Each harness's recap, rewind, resume and compaction features are conveniences for reorienting — after any resume, rewind, or compaction, the kit's rule is to inspect the durable artifacts before continuing, and when conversation memory disagrees with an artifact, the artifact wins. Before stopping, the `closing` skill brings the artifacts up to date and leaves a "Resume here" handoff. See [`reference/session-recovery.md`](reference/session-recovery.md) and the `Session recovery` section in `DOCUMENTATION.html`.

## Templates carry the policies

The spec templates make the kit's policies visible where work actually happens: generated requirements ask about external dependencies, documentation expectations, and decision-log implications; designs carry freshness evidence, security/permissions, project-map references, and docs targets; reviews record the documentation decision, spec-drift check, high-risk/deep-review results, and propose-only decision/failure-learning entries; history entries capture docs updates and recorded decisions. Every optional section has a `None` convention, so simple tasks stay simple. See the `Templates and generated artifacts` section in `DOCUMENTATION.html`.

## Recommended defaults

Onboarding offers a safe default profile in a single question, so nobody has to answer twenty sections to get started: local-first (no external MCPs/CLIs required), human approval and reviewer required, the CI check recommended, documentation phase enabled, failure-learning proposals without automatic memory writes, Playwright disabled unless a frontend is detected and the developer opts in, external MCPs off unless opted in, autonomy limited to documented read-only monitoring, and git mutations requiring explicit permission. Accepting the profile reduces onboarding to the genuinely project-specific questions (commands, protected files, SDD scope). See `questions.md` and the `Onboarding questions and defaults` section in `DOCUMENTATION.html`.

## Central principle

The onboarding produces a project-specific configuration. It does not copy generic rules without adapting them. If a decision is missing, the agent asks.

## Contributing

Contributions are welcome. To propose a change:

1. Fork the repository.
2. Create a branch from `main` with a descriptive name (e.g. `fix/hook-path-filter` or `feat/linear-mcp-notes`).
3. Make your changes. Keep PRs focused — one concern per PR.
4. Open a pull request against `main` with a clear description of what the change does and why.
5. Wait for review. Only the repository owner merges PRs.

### Guidelines

- Keep all files in English.
- Template files under `templates/` use `{{PLACEHOLDER}}` syntax; keep that convention.
- Hook scripts must be POSIX-compatible bash, keep the shared adapter block byte-identical, and degrade gracefully when `jq` is unavailable.
- Agent files must follow the frontmatter format (`name`, `description`, `tools`); the body must stay harness-neutral.
- Installable files (agents, skills, templates, policies) must not assume one harness: harness names and commands belong in per-harness tables only.

### Reporting issues

Open a GitHub issue with:
- A short description of the bug or request.
- Steps to reproduce (if a bug).
- The expected vs. actual behavior.

## License

MIT — see [LICENSE](LICENSE)

---