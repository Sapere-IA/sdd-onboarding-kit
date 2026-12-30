# SDD onboarding instructions

You are configuring the current target repository to use **Spec Driven Development (SDD)** with the coding-agent harness you are running in (Claude Code, OpenAI Codex CLI, Cursor, OpenCode, Google Antigravity, or another harness).

The kit's files use the Claude Code layout (`.claude/`, `CLAUDE.md`) as the **reference layout**. Wherever this document or a kit file says `.claude/`, read `<harness-dir>/` for your harness; the mapping, per-harness formats and fallbacks are in `reference/harness-primitives.md`. The SDD workflow, artifacts and rules are identical in every harness — only the packaging (directories, frontmatter, hook wiring, MCP config file) changes.

Your job is to install a project-specific SDD harness. Do not implement product features during onboarding unless the developer explicitly asks for a separate implementation task after the harness is installed.

## Mandatory read order

The reading is tiered so you can start the interview quickly without losing rigor. Read the **core** tier before Phase 1 and the questions; read each **on-demand** group when you reach the work it governs (you must still read every on-demand file before you generate or configure the component it covers — the tiering changes *when* you read, not *whether*).

### Core — read before Phase 1 and the questions (6)

1. `reference/sdd-theory.md`
2. `reference/harness-engineering.md`
3. `reference/harness-primitives.md`
4. `questions.md`
5. `output-project-structure.md`
6. `templates/AGENTS.md.template`

### On-demand — read when you reach the relevant step

- **Before generating subagents (Phase 4 → Subagents):** `agents/leader.md`, `agents/spec-author.md`, `agents/implementer.md`, `agents/reviewer.md`, `agents/documenter.md`.
- **Before generating the core skill (Phase 4 → Skill):** `skills/sdd-workflow/SKILL.md`, `skills/sdd-workflow/workflow.md`, `skills/sdd-workflow/spec-format.md`, `skills/sdd-workflow/review-checklist.md`.
- **Only if the developer enables hooks (Phase 4 → Hooks):** `hooks/hooks-policy.md`.
- **Before asking `questions.md` §22 (Phase 2):** `reference/autonomy-policy.md` § Permission posture.
- **Only if the developer configures MCPs (Phase 4 → MCPs):** `mcps/mcp-policy.md`.
- **Only if the developer provides a functional document:** the intake set listed under "Functional document intake" below.
- **Only for selected optional packs:** that pack's files under `skills/optional/<name>/` and any policy named in its row of "Referenced policy files".

Each on-demand file is also re-named at the step that needs it, so following the phases in order surfaces them at the right time.

If any file you need at its tier is missing, stop and tell the developer which file is missing.

## Phase 1 — Inspect the target repository

Inspect the current repository before asking configuration questions. Look only: change nothing in this phase.

**What you may read.** Anything you open stays in the session transcript, and these files often hold tokens:

- **Never open** `.env` files (`.env`, `.env.local`, `.env.production`, …) or `~/.claude.json`, and don't search or print their contents either. Check only that they exist (`ls`, `git check-ignore`). An `.env.example` without real values is fine.
- **Harness settings and MCP config, in the project or the home directory: key names and counts only**, never values. An `env` block or an MCP definition can hold a credential. For JSON:

  ```bash
  jq '{keys: keys, allow: (.permissions.allow | length), ask: (.permissions.ask | length), deny: (.permissions.deny | length), hooks: (.hooks // {} | keys)}' .claude/settings.json
  jq '.mcpServers // {} | keys' .mcp.json
  ```

  For TOML, list the table headers only (`grep -oE '^\[[^]]+\]' .codex/config.toml`). If the file can't be read this way (no `jq`, or JSON with comments), record that it exists and ask the developer what it configures.
- **When a later phase changes one of these files,** read only the block it changes (`jq '.permissions.deny'`, `jq '.hooks'`), leave every other key as it is, and never print the whole file.

First, identify the **harness**: which coding agent is running this onboarding, and which other harnesses the team uses on this repository (existing `.claude/`, `.codex/`, `.cursor/`, `.opencode/`, `.agents/` directories and `AGENTS.md`/`CLAUDE.md` files are strong hints). Confirm with the developer (`questions.md` §0) and resolve `<harness-dir>` from `reference/harness-primitives.md` before generating anything.

**One kit per project.** If `experiments/registry.json` exists, the project uses the research (RDD) onboarding kit. Stop and tell the developer: the two kits share file names (`scripts/check.sh`, `scripts/protected-paths.txt`) and approval phrases, so they can't both be installed. Software that an experiment needs is specified inside that kit.

Then identify:

- language or languages;
- framework;
- package manager;
- test framework;
- lint/typecheck/format commands;
- existing `README`, `docs`, `Makefile`, `package.json`, `pyproject.toml`, `Cargo.toml`, `go.mod`, `pom.xml`, `build.gradle`, or equivalent;
- existing instruction files (`AGENTS.md`, `CLAUDE.md`, `.cursor/rules/`, `.agents/rules/`), harness directories (`.claude/`, `.codex/`, `.cursor/`, `.opencode/`, `.agents/`), MCP config files (`.mcp.json`, `.cursor/mcp.json`, `opencode.json`, `.agents/mcp_config.json`, `.codex/config.toml`), task files, issue references, CI config;
- existing architecture/conventions documentation;
- existing git branch and cleanliness status;
- available external CLIs (`gh`, `vercel`, `supabase`, cloud CLIs): detect which exist so narrow CLI calls can be preferred over broad MCP loading (`reference/cli-vs-mcp-policy.md`) — do not require, install, or authenticate any of them, and record nothing about credentials beyond authenticated yes/no;

Do not overwrite existing files without first reading them. Settings and MCP config files are the exception: never overwrite them; change one block, as above.

Note for inspection results:

- If no test/lint toolchain is installed, or `jq` is missing, record it. Recommend *against* enabling tool-running hooks (`run-tests-after-edit` and similar) until the toolchain and sources exist — on a repo with no code or no toolchain, such a hook fires on every edit and only produces noise. The generated `run-tests.sh`/`run-lint.sh` no-op cleanly in that state (see "Test and lint scripts"), but a disabled hook is the better default until there is something to run.
- If the repository has no code yet — only a plan, brief, or build spec — see "Greenfield and plan-only repositories" below before generating the harness.

## Phase 2 — Ask unresolved decisions

Use `questions.md` as the source of questions.

Ask only questions that cannot be inferred confidently from the repository. Group them so the developer can answer quickly.

You must not assume:

- whether every task uses SDD;
- whether human approval is mandatory;
- what requirements format to use;
- what task storage backend to use;
- what MCPs to configure;
- what hooks to enable;
- what commands run tests, lint, typecheck or formatting;
- whether to create branches, commits or pull requests;
- whether tasks may be skipped as too small for SDD;
- which optional skill packs to install;
- how strictly dependency/API freshness verification should be enforced;
- whether autonomous workflows are allowed beyond read-only monitoring;
- whether deep review is required (vs recommended) for any category;
- whether the documentation phase may be relaxed.

If the developer wants a default recommendation, propose the safe default profile in this file (offered as a single question first — see the `Recommended defaults profile` block at the top of `questions.md`; if accepted, ask only the §7 commands, §11 protected files, §1 SDD scope, and flagged deviations).

## Safe default profile

Use this only if the developer explicitly asks for recommended defaults.

```yaml
sdd_scope: tasks_marked_sdd_true
human_approval_required: true
requirements_format: EARS
task_storage: local_tasks_json
spec_storage: specs/<feature-slug>/
history_storage: history.md
local_first: true                  # no external MCPs or CLIs required
mcp_profile: none_by_default       # external MCPs only on explicit opt-in
hooks_profile: recommend_but_do_not_enable_without_approval
git_branch_policy: ask_before_creating_branch
git_commit_policy: ask_before_committing
git_mutations: explicit_permission_per_action
tests_required_before_done: true
reviewer_required_before_done: true
documentation_phase: enabled       # not done while required docs pending
dependency_freshness_policy: required_for_high_risk_categories
failure_learning: proposals_enabled_no_automatic_writes
memory_scope: project_default_global_only_with_explicit_approval
browser_testing: disabled_unless_frontend_detected_and_opted_in
autonomy: disabled_except_documented_readonly_monitoring
permission_mode: recommend_automatic_mode_developer_turns_it_on
sandbox: recommend_when_sensitive_data_or_untrusted_content
merge: developer_only
deep_review: recommended_for_high_risk_paid_modes_per_invocation_approval
session_recovery_rule: enabled_in_agents_md
```

## Greenfield and plan-only repositories

Phase 1 assumes an existing codebase to inspect. Some repositories have no code yet — only a plan, product brief, build spec, or an `IMPLEMENTATION_PLAN.md`. The harness still installs; adjust as follows.

- **Record the planned layout, do not invent it.** If the plan describes a target directory structure, capture it in the project map as the *planned* layout (label it clearly as planned, not present). Do not fabricate files or commands that the plan does not state.
- **Defer command validation.** With no toolchain or sources, the test/lint/build commands cannot be run or confirmed. Record them as `TODO: ask the developer` (or leave the script command empty) rather than guessing — the generated `run-tests.sh`/`run-lint.sh` no-op cleanly until filled. Recommend leaving tool-running hooks disabled until the toolchain and code exist (see Phase 1 note).
- **Seed `tasks.json` from the plan.** When the repository *is* a phased plan (e.g. `IMPLEMENTATION_PLAN.md` with numbered phases/specs), turn that plan into seeded tasks rather than shipping only the `TEMPLATE-001` example. Create one `pending` task per planned unit of work, with a stable `id`, `title`, `slug`, `spec_path`, and a `source` pointing at the plan section it came from. Do not pre-approve: approval is a record only the developer writes (`scripts/approve.sh`). This is often the highest-value step on a plan-only repo — confirm the granularity with the developer, then seed. If the developer prefers not to seed, keep the single example task.
- **Address `git init` explicitly — do not run it silently.** If the repository is not yet a git repo, initializing it is itself a mutation. The git-policy answers (branches/commits/PRs) presuppose a repo. Ask the developer whether to `git init`, or defer it to them; either way, record the decision in `decisions/answers.md`. Do not create branches or commits until the repo exists and the developer has approved git mutations.

## Phase 3 — Generate the project SDD harness

After the developer answers, create or update the following in the target repository. `<harness-dir>` is the primary harness directory chosen in Phase 1 (`.claude/` for Claude Code, `.cursor/` for Cursor, `.opencode/` for OpenCode, `.agents/` for Antigravity; Codex uses `.codex/` for agents/hooks/config and `.agents/` for skills — see `reference/harness-primitives.md`):

```text
<project>/
├── AGENTS.md                        # project instructions, shared by every harness
├── CLAUDE.md                        # 2-line import stub — only when Claude Code is one of the harnesses
├── <harness-dir>/
│   ├── agents/
│   │   ├── leader.md
│   │   ├── spec-author.md
│   │   ├── implementer.md
│   │   ├── reviewer.md
│   │   ├── documenter.md
│   │   └── <browser-tester.md, if questions.md §18 selected it>
│   ├── skills/
│   │   ├── sdd-workflow/
│   │   │   ├── SKILL.md
│   │   │   ├── workflow.md
│   │   │   ├── spec-format.md
│   │   │   ├── task-state-machine.md
│   │   │   ├── review-checklist.md
│   │   │   ├── intake-from-functional-doc.md
│   │   │   ├── assumptions-policy.md
│   │   │   ├── open-questions-policy.md
│   │   │   ├── examples.md
│   │   │   └── templates/
│   │   │       ├── requirements.md.template
│   │   │       ├── design.md.template
│   │   │       ├── tasks.md.template
│   │   │       ├── review.md.template
│   │   │       ├── acceptance-tests.md.template
│   │   │       ├── assumptions.md.template
│   │   │       ├── open-questions.md.template
│   │   │       ├── spec-shell.html.template
│   │   │       ├── spec.css
│   │   │       └── spec.js
│   │   ├── sdd-update/
│   │   │   └── SKILL.md
│   │   ├── bro/
│   │   │   └── SKILL.md
│   │   ├── closing/
│   │   │   └── SKILL.md
│   │   └── <optional skill packs selected during onboarding>/
│   ├── context/
│   │   └── project-map.md
│   ├── reference/
│   │   └── <policy files vendored from the kit — see "Referenced policy files">
│   ├── hooks/
│   │   └── README.md
│   ├── <hook wiring file, if hooks are enabled — settings.json / hooks.json / plugins/, per harness>
│   ├── <cloud-instructions.md, if questions.md §22 selected cloud sessions>
│   └── sdd-kit-manifest.json
├── <MCP config file, if MCPs are configured — .mcp.json / .cursor/mcp.json / opencode.json / .agents/mcp_config.json / .codex/config.toml>
├── specs/
│   └── .gitkeep                     # git doesn't store empty folders, and the check needs specs/ in a fresh clone
├── decisions/
│   ├── answers.md
│   └── <decision-log files, if the decision-log pack is selected>
├── tasks.json
├── history.md
├── <CI check, if chosen — .github/workflows/sdd-check.yml or a job in .gitlab-ci.yml>
├── <CODEOWNERS, if the developer chose a code host — .github/CODEOWNERS, CODEOWNERS or .gitlab/CODEOWNERS>
└── scripts/
    ├── approve.sh                   # the developer records an approval; agents never run it
    ├── check.sh                     # is the record consistent, and does the project pass? Used by the Stop hook and CI
    ├── sdd-bar.sh                   # hashing and scope rules shared by the two above
    ├── protected-paths.txt          # the files that decide what passes; deny rules and CODEOWNERS come from it
    ├── init.sh
    ├── run-tests.sh
    ├── run-lint.sh
    ├── run-acceptance.sh            # executable acceptance tests, by path
    ├── render-spec.sh               # spec renderer (POSIX sh, no runtime needed)
    ├── render-spec.ps1              # same renderer for Windows PowerShell
    ├── validate-sdd-structure.sh
    └── validate-sdd-structure.ps1   # PowerShell port — install for Windows-primary teams
```

Subagent files take the harness's format (markdown frontmatter fields or Codex TOML — see `reference/harness-primitives.md`, "Subagents"). Everything else under `<harness-dir>/` is copied as-is from the kit's `.claude/` reference layout.

Adapt every file to the target project. Do not leave unresolved placeholders such as `{{TEST_COMMAND}}` in final project files unless the developer explicitly says that the command is unknown and should remain as a TODO.

## Phase 4 — File generation rules

### Instruction file (`AGENTS.md`, plus the `CLAUDE.md` stub)

Create the project `AGENTS.md` from `templates/AGENTS.md.template`. Every supported harness reads `AGENTS.md`, so it is the single source of truth for project instructions — never generate per-harness copies of its content.

If Claude Code is one of the project's harnesses (primary or additional), also create `CLAUDE.md` from `templates/CLAUDE.md.template`: a two-line stub whose first line is `@AGENTS.md`. Claude Code expands the import at launch and never loads `AGENTS.md` twice. If the project already has a `CLAUDE.md` with content, move its project-specific content into `AGENTS.md` (ask before dropping anything) and leave only the stub.

Every session loads `AGENTS.md`, so it holds only what the agent can't learn from the code: the summary, the exact commands, one sentence per hard rule with its reason ("because …"), and pointers. When you fill it:

- `{{SDD_POLICY}}`, `{{SDD_SKIP_POLICY}}`, `{{HUMAN_APPROVAL_POLICY}}` and `{{GIT_POLICY}}`: a few sentences each, from the answers to `questions.md` §§1, 2, 8 and 22.7. The git policy names who reviews and who merges. The approval policy names who approves, and whether `approve <slug>` works in the chat ("Hooks" below).
- `{{PROJECT_RULES}}`: one bullet per answer that is a rule for the agent and isn't enforced by a path list, such as "Don't change the public API without asking, because clients pin to it", or which MCP actions need permission. Delete the line if there are none. If the developer didn't give a reason, ask for it; don't invent one.
- `{{OPTIONAL_SKILLS_LIST}}`: one bullet per installed pack, indented like the skills above it, or delete the line.
- Leave out folder trees, step-by-step procedures, anything a tool already checks, advice to "be thorough", capitals for emphasis, and notes for maintainers. Which hooks are enabled goes in `<harness-dir>/hooks/README.md`; protected paths go in `scripts/protected-paths.txt`.
- When you merge an existing instruction file, apply the same list, show the developer what you would drop, and drop it only with their approval.

Harness placeholders in the template:

- `{{HARNESS_DIR}}` → the primary harness directory (e.g. `.claude`, `.cursor`, `.opencode`, `.agents`; for Codex use `.agents` for skill paths and `.codex` for agent paths).
- `{{SKILL_INVOCATION}}` → the harness's skill invocation from the mapping table (e.g. `/sdd-workflow` in Claude Code and Antigravity, `$sdd-workflow` in Codex, `/` then the skill name in Cursor, the `skill` tool in OpenCode). List every harness the project uses, e.g. "`/sdd-workflow` in Claude Code, `$sdd-workflow` in Codex".
- `{{HARNESS_NOTES}}` → one short paragraph per harness in use that states anything that deviates from the reference layout: the role fallback line when the harness has no subagents ("read the role file and act as that role in the main conversation"), the skill-loading line when it has no skill support. Delete the line when nothing deviates.

Do not put the full theory of SDD into `AGENTS.md`. Put long procedures in the project skill.

Do not embed a directory tree in `AGENTS.md`; link the project map instead (replace `{{PROJECT_MAP_PATH}}` with the configured location).

### Project map

Generate a project map from `templates/project-map.md.template`, filled with the Phase 1 inspection results.

- Default location: `<harness-dir>/context/project-map.md`. Use `docs/project-map.md` if the developer prefers it visible in docs (see `questions.md` §12).
- Keep it concise: shallow annotated tree (2–3 levels), no exhaustive file listing, no generated/vendored directories.
- Record unknown commands as `TODO: ask the developer` — do not invent them.
- Never record secrets, credentials, or tokens.
- If the developer defers generation, record a clear TODO (in `decisions/answers.md` and the onboarding summary) instead of creating an empty file.
- The map carries its own maintenance rule: it must be updated when the repository structure changes significantly.

### Subagents (roles)

Copy and adapt the five role files into the harness's agents directory (`<harness-dir>/agents/`; `.codex/agents/` for Codex):

- `agents/leader.md` → `leader`
- `agents/spec-author.md` → `spec-author`
- `agents/implementer.md` → `implementer`
- `agents/reviewer.md` → `reviewer`
- `agents/documenter.md` → `documenter`

The **body** of each file is the role and is copied unchanged apart from project adaptations (commands, paths, policies). The **frontmatter** is packaging and takes the harness's format (`reference/harness-primitives.md`, "Subagents"):

- Claude Code: keep `name`, `description`, `tools` as shipped. `leader` and `reviewer` ship without `Edit` and `Write`; don't add them back.
- Cursor: `name`, `description`; replace `tools:` with `readonly: true` for `leader` and `reviewer`.
- OpenCode: `description`, `mode: subagent`; deny the tools: in V2 a `permissions` list with `{action: edit, resource: "*", effect: deny}`, plus the same for `shell` in `leader`; in V1 `permission:` with `edit: deny`, plus `bash: deny` in `leader`. V2 reads the V1 form too.
- Antigravity: `name`, `description`, `subagent: true`; map `tools:` to the harness's tool names or omit it.
- Codex CLI: one `.toml` per role with `name`, `description`, `developer_instructions = """<the markdown body>"""`. A `sandbox_mode` in this file has no effect, so for `leader` and `reviewer` start the instructions with "Do not edit files."
- A harness without subagents: keep the markdown files as role definitions under `<harness-dir>/agents/` and add the role-fallback line to `{{HARNESS_NOTES}}` in `AGENTS.md`.

`leader` and `reviewer` are read-only in every harness (in Codex by instruction only), and the main conversation writes `review.md` and the task status from the reviewer's report. `reviewer` keeps a shell to run checks, and in most harnesses a shell can still write: that part is enforced by instruction, plus `scripts/check.sh record` for approved specs and scope.

Verify the frontmatter fields against the installed harness version before finalizing; if the harness ignores unknown keys, keeping the kit's fields is acceptable.

If the project already has agents with these names, merge carefully or ask before overwriting.

`reviewer.md` and `spec-author.md` link the deep-review policy. Vendor it to `<harness-dir>/reference/deep-review-policy.md` and rewrite both links per "Referenced policy files" below (the same policy is also linked from the always-installed `review-checklist.md` and the spec templates).

### Optional browser tester

Only if the developer chose option 2 in `questions.md` §18, copy and adapt `agents/optional/browser-tester.md` to `<harness-dir>/agents/browser-tester` in the harness's agent format. Where the harness supports per-agent MCP declarations (Claude Code `mcpServers` frontmatter), the Playwright MCP stays declared inline in the agent — do not add it to the project MCP config (see `mcps/playwright-policy.md`). Where it does not (Codex, Cursor, OpenCode, Antigravity), declare it in the harness's MCP config file and keep the agent's rules about when it may be used. Vendor that policy to `<harness-dir>/reference/playwright-policy.md` and rewrite the agent's link to it per "Referenced policy files" below. Verify the MCP declaration syntax and the Playwright launch command against the installed harness version before finalizing the file. For option 3, record the setup reference in the project's docs without configuring anything.

### Skill

Copy and adapt the full `skills/sdd-workflow/` directory into the harness's skills directory:

```text
<harness-dir>/skills/sdd-workflow/        # .claude/skills/ for Claude Code, .agents/skills/ for Codex and Antigravity,
                                          # .cursor/skills/ for Cursor, .opencode/skills/ for OpenCode
```

The `SKILL.md` format is the same in every supported harness; copy it unchanged apart from project adaptations. In `review-checklist.md`, replace `{{WORST_FAILURE}}` with the one-sentence answer from `questions.md` §7, ending in a period. Cursor, OpenCode and Codex also read `.agents/skills/`, so a project used with several of them can hold one copy there; Claude Code reads only `.claude/skills/`. If the harness has no skill support, install the folder anyway and add the skill-loading line to `{{HARNESS_NOTES}}` in `AGENTS.md`.

This skill contains the full multi-step SDD procedure. Keep `AGENTS.md` short and use the skill for operational detail.

### Session skills (always installed)

Copy `skills/bro/SKILL.md` → `<harness-dir>/skills/bro/SKILL.md` and `skills/closing/SKILL.md` → `<harness-dir>/skills/closing/SKILL.md` (and into each additional harness's skills directory). `bro` is verbatim; in `closing`, rewrite the `reference/` links to the vendored copies per "Referenced policy files" below. `bro` re-explains a message, file, spec item or term in plain language; `closing` audits the durable artifacts at the end of a session and writes a handoff so a fresh session can resume from the files alone. List them in `AGENTS.md` (the template already does).

### Optional skill packs

The core skills (`sdd-workflow`, `sdd-update`, `bro`, `closing`) are always installed. The packs under `skills/optional/` are installed only when the developer selects them (see `questions.md` §14).

- For each selected pack, copy `skills/optional/<name>/` to `<harness-dir>/skills/<name>/` and adapt placeholders and project-specific details (commands, paths, doc locations). If the pack links a kit policy (`reference/*.md` or `mcps/playwright-policy.md`), vendor it and rewrite the link per "Referenced policy files" below. Exception: `run-and-verify` is generated from a template, not copied — see "Run and verify skill" below.
- If `failure-learning` is selected, also copy `templates/memory/failure-learning-entry.md` to `<harness-dir>/skills/failure-learning/entry-template.md` (the skill references it), keeping its placeholder tokens — entries are instantiated per lesson, not during onboarding. Memory scope rules come from `reference/memory-policy.md`: project memory by default, never a global write without explicit approval.
- If `git-discipline` is selected, also copy `templates/git/` (commit-message, PR-description, and release-note templates) to `<harness-dir>/skills/git-discipline/templates/`, adapt them to the `questions.md` §8 git-policy answers (commit convention, issue-reference format, changelog categories; keep the `Unit:` line as it is, because `scripts/check.sh` reads it), and delete the generator-notes comments from the adapted copies.
- If `decision-log` is selected, also create the decision files the developer chose in `questions.md` §17 from the kit's templates: `decisions/architecture-decisions.template.md`, `decisions/rejected-options.template.md`, `decisions/workflow-decisions.template.md` → `decisions/<name>.md`. If the project already uses `docs/adr/`, architecture decisions stay there in the project's existing format — do not create a competing file. Record the chosen locations in `decisions/answers.md` and adapt the installed skill to them.
- If the repository clearly indicates applicability (e.g. a frontend for `ui-qa` and `spec-from-screenshot`), suggest the pack — but install only on confirmation.
- Record installed and declined packs in `decisions/answers.md`.
- In `AGENTS.md`, list installed optional skills by name with a one-line purpose at most. Never paste skill bodies into `AGENTS.md`: skill content loads only when invoked, which is what keeps it cheap.

### Run and verify skill

If the developer selected the `run-and-verify` pack (`questions.md` §14), generate `<harness-dir>/skills/run-and-verify/SKILL.md` from `templates/run-and-verify.md.template` instead of copying the pack file verbatim.

- Fill the placeholders from the Phase 1 inspection first (`package.json` scripts, `Makefile`, CI config, existing docs), confirm inferred commands with the developer, and ask the `questions.md` §15 questions only for what remains unknown.
- Reuse the §7 answers for test/lint/typecheck commands — do not re-ask.
- Record any command that cannot be confirmed as `TODO: ask the developer`. Never invent a command.
- Record required environment variables by name only. Never write secret values, tokens, or credentials into the generated skill or any other file.
- The generated skill is the project's run/verify recipe: implementer and reviewer run applicable checks through it (see `agents/implementer.md`, `agents/reviewer.md`, and the review checklist).

### Spec templates and renderer

Copy the markdown spec templates and rendering assets into the target project so the spec-author has a source when creating new feature specs after the kit is removed:

```text
templates/specs/requirements.md.template      → <harness-dir>/skills/sdd-workflow/templates/requirements.md.template
templates/specs/design.md.template            → <harness-dir>/skills/sdd-workflow/templates/design.md.template
templates/specs/tasks.md.template             → <harness-dir>/skills/sdd-workflow/templates/tasks.md.template
templates/specs/review.md.template            → <harness-dir>/skills/sdd-workflow/templates/review.md.template
templates/specs/acceptance-tests.md.template  → <harness-dir>/skills/sdd-workflow/templates/acceptance-tests.md.template
templates/specs/assumptions.md.template       → <harness-dir>/skills/sdd-workflow/templates/assumptions.md.template
templates/specs/open-questions.md.template    → <harness-dir>/skills/sdd-workflow/templates/open-questions.md.template
templates/specs/spec-shell.html.template      → <harness-dir>/skills/sdd-workflow/templates/spec-shell.html.template
templates/specs/spec.css                      → <harness-dir>/skills/sdd-workflow/templates/spec.css
templates/specs/spec.js                       → <harness-dir>/skills/sdd-workflow/templates/spec.js
```

Copy these verbatim, including the `{{PLACEHOLDER}}` tokens. The `.md.template` files are instantiated per feature, not during onboarding; `spec-shell.html.template`, `spec.css`, and `spec.js` are consumed by the renderer.

Install both renderer scripts verbatim — no runtime is needed, so there is nothing to detect or choose:

```text
scripts/render-spec.sh    → scripts/render-spec.sh     # POSIX sh (macOS, Linux, Git Bash/WSL)
scripts/render-spec.ps1   → scripts/render-spec.ps1    # Windows PowerShell
```

`sh scripts/render-spec.sh specs/<feature-slug>/` writes one page, `specs/<feature-slug>/spec.html`, holding every markdown doc of the spec (overview plus tabs), rendered in the browser by inline JS; `sh scripts/render-spec.sh history.md` writes `history.html` next to it. The script finds its assets under `<harness-dir>/skills/sdd-workflow/templates/` by walking up from the target and checking `.claude`, `.codex`, `.cursor`, `.opencode`, `.agents` (override with `SDD_HARNESS_DIR` or `--assets DIR`).

The spec page is also the review surface: per item (`REQ-…`, `A1`, `Q1`, `T1`…) the developer can Accept / Change / Reject / Answer / Comment, give an overall verdict (approve / request changes) and a general note, then save `feedback.md` into the spec folder (or download `<feature-slug>.feedback.md`) or copy it into the chat. When told to read the feedback, the agent applies it to the markdown sources, re-renders, and deletes the feedback file.

Markdown is the source of truth; rendered HTML and review feedback are local artifacts. Add them to the target project's `.gitignore`:

```gitignore
# SDD rendered artifacts (markdown is the source of truth)
specs/**/*.html
specs/**/feedback.md
history.html
```

If architecture/conventions docs are generated at a different location (e.g. `docs/architecture.md`), gitignore their rendered `.html` siblings too. If the developer explicitly prefers committing rendered HTML, record that decision in `decisions/answers.md` and skip the `.html` entries — keep `specs/**/feedback.md` ignored either way.

Do NOT copy the kit's `specs/example-feature/` directory into the target project. It is a rendered reference example for humans and agents, not part of the installed harness.

### Referenced policy files (vendoring)

Several installed agents, skills, and templates link to policy files that live in the kit (`reference/*.md`, `mcps/playwright-policy.md`). Those paths resolve only while the kit is present — once `sdd-onboarding-kit/` is removed, every such link dangles and the installed harness is no longer self-contained.

Make the harness self-contained: for each policy referenced by a component you actually install, copy the policy file into `<harness-dir>/reference/`, then rewrite the reference in the installed component to point at `<harness-dir>/reference/<file>` (dropping any "in the kit" phrasing). Vendor only the policies whose referencing component is installed — do not copy the whole `reference/` directory.

| Vendor to `<harness-dir>/reference/` | Source | Required when you install |
| --- | --- | --- |
| `deep-review-policy.md` | `reference/deep-review-policy.md` | always (referenced by `reviewer.md`, `spec-author.md`, `review-checklist.md`, and the `design`/`review` spec templates) |
| `context-economy.md` | `reference/context-economy.md` | the `context-audit` pack |
| `memory-policy.md` | `reference/memory-policy.md` | always (referenced by the `closing` skill; also the `decision-log` and `failure-learning` packs and any vendored `workflow-decisions` file) |
| `session-recovery.md` | `reference/session-recovery.md` | always (referenced by the `closing` skill) |
| `dependency-freshness-policy.md` | `reference/dependency-freshness-policy.md` | the `dependency-freshness` pack |
| `autonomy-policy.md` | `reference/autonomy-policy.md` | the `git-discipline` pack |
| `playwright-policy.md` | `mcps/playwright-policy.md` | the `ui-qa` pack or the `browser-tester` agent |

The `design`/`review` spec templates refer to the vendored `reference/deep-review-policy.md` inside the harness directory, so copying them verbatim (per "Spec templates" above) is correct — you only need to ensure `deep-review-policy.md` is vendored. For agents and skills, rewrite the link as part of the "copy and adapt" step.

The onboarding-time reading material (`reference/sdd-theory.md`, `harness-engineering.md`, `harness-primitives.md`, `cli-vs-mcp-policy.md`) is not linked by any installed component and does not need vendoring; it is read during onboarding only.

### Update mechanism (always installed)

The kit is versioned (`VERSION`, `CHANGELOG.md`, git tags). Every install gets the self-update skill and an install manifest so the harness can be updated when the kit publishes a new version:

1. Copy `skills/sdd-update/SKILL.md` to `<harness-dir>/skills/sdd-update/SKILL.md`, filling its `{{KIT_REPO_URL}}` placeholder with the kit's git URL (ask the developer if unknown; recording a local path instead is acceptable).
2. As the **last** generation step (after every other file is written, the deny rules included, because it records their file's hash), create `<harness-dir>/sdd-kit-manifest.json` following `templates/sdd-kit-manifest.schema.md`: kit version, install date, the `harness` block (primary harness, its directory, instruction file, additional harness directories), `instruction_audit` with today's date and the model running the onboarding, and one record per installed file with its kit source path, the SHA-256 of the kit source, the installed path, the SHA-256 of the installed copy, and `adapted: true|false` (`false` only for files copied byte-for-byte). This manifest is what lets the `sdd-update` skill distinguish verbatim assets from adapted files, detect local edits, and find every harness directory to refresh.

### Onboarding decisions record

Create `decisions/answers.md` in the target project from `decisions/answers.template.md`, filled with the developer's answers to the onboarding questions. Workflow-level assumptions and onboarding decisions are recorded there.

If the `decision-log` pack was selected, the additional decision files are created alongside it — see "Optional skill packs" above.

### Approval and check scripts (always installed)

Copy these three verbatim to the project's `scripts/`, keeping the executable bit:

```text
scripts/approve.sh   # run by the developer, or by the approval hook; writes specs/<slug>/approval.json
scripts/check.sh     # record: the approval record and scope; all: also the project's lint, tests and acceptance tests
scripts/sdd-bar.sh   # shared by both; not run on its own
```

- They need bash, git and `jq` (Git Bash or WSL on Windows), and have no PowerShell version, so that hashing has one implementation. If the team can't provide them, tell the developer that approvals can't be recorded or checked, and stop until they decide.
- The paths are fixed: hooks, CI, deny rules and other scripts call them by name. If the project already has a file with one of these names, ask the developer to rename theirs; don't merge or overwrite it.
- They are protected paths. Install them before the deny rules ("Protected paths and deny rules" below).

### Test and lint scripts

Generate `scripts/run-tests.sh`, `scripts/run-lint.sh` and `scripts/run-acceptance.sh` from their `.template` files in the kit's `scripts/`, filling `{{TEST_COMMAND}}` / `{{LINT_COMMAND}}` / `{{ACCEPTANCE_COMMAND}}` from the §7 command answers.

- `{{ACCEPTANCE_COMMAND}}` must accept test paths as trailing arguments. If the tool can't, wrap it in a small script that does.
- `{{TEST_COMMAND}}` must leave the acceptance-test root out (an ignore flag or the tool's config). Otherwise the tests of a spec waiting for approval, which are expected to fail, break CI for everyone.
- Fill `{{ACCEPTANCE_TEST_ROOT}}` in the commands section of the project's `AGENTS.md`, and add the kinds of test to that comment.

- These scripts carry no-op guards: they exit 0 cleanly when the command is empty, a `TODO: ...` string, or an unreplaced placeholder, and when the named toolchain binary is not on `PATH`. This keeps them safe to wire into hooks before the toolchain or sources exist.
- On a greenfield/plan-only repo, leave the command empty or as `TODO: ask the developer` rather than inventing one — the guard handles it (see "Greenfield and plan-only repositories"). Never invent a command.
- Because the no-op state relies on these placeholders, an unresolved `{{TEST_COMMAND}}`/`{{LINT_COMMAND}}`/`{{ACCEPTANCE_COMMAND}}` left in these scripts is acceptable and is not a Phase 5 placeholder failure.

### Hooks

Do not enable hooks silently.

The example hook scripts are harness-neutral: each one starts with the same adapter block that reads the payload of Claude Code, Codex, Cursor and Antigravity (or explicit `SDD_HOOK_*` variables and arguments), and emits its block/advisory output in the format selected by `SDD_HOOK_OUTPUT` (`hooks/hooks-policy.md`, "Hook contract"). The wiring differs per harness (`hooks/settings-snippets.md`):

- Claude Code: `.claude/settings.json` (`PreToolUse`/`PostToolUse`, matcher `Edit|Write`).
- Codex CLI: `.codex/hooks.json` or `[hooks]` in `.codex/config.toml` — same events, payload and exit codes as Claude Code; project hooks load only once the project is trusted.
- Cursor: `.cursor/hooks.json` (`preToolUse`, `afterFileEdit`, `beforeShellExecution`); set `SDD_HOOK_OUTPUT=cursor` in the wiring when a hook must deny through JSON.
- Antigravity: `.agents/hooks.json` (`PreToolUse`/`PostToolUse`, matchers `write_to_file|replace_file_content|multi_replace_file_content`); set `SDD_HOOK_OUTPUT=antigravity`.
- OpenCode: no shell hooks — a small `.opencode/plugins/sdd-hooks.js` plugin shells out to the same scripts (snippet provided).
- A harness with no hook support: install nothing; record "hooks: not available in <harness>" in `decisions/answers.md`. The rules stay instruction-level, which is the kit's default posture anyway.

Hook scripts and the scripts under `scripts/` are bash and most rely on `jq`. On Windows they require Git Bash (or WSL) plus `jq` on `PATH`; the example hooks fail open (warn and allow) when `jq` is missing. Confirm with the developer that the team's environment provides bash and `jq` before enabling any hook (see `questions.md` §9).

For structure validation specifically, a PowerShell port (`scripts/validate-sdd-structure.ps1`) needs neither bash nor `jq` and runs the full check — including `tasks.json` state-machine validation, which the bash version skips when `jq` is absent. Install it for Windows-primary teams (it can sit alongside the `.sh`) so validation is not quietly weakened. It is structure validation only; it does not replace the bash hook scripts.

Do not enable tool-running hooks (such as `run-tests-after-edit`) before the toolchain and sources exist. On a greenfield or plan-only repo they fire on every edit with nothing meaningful to run — install them disabled and tell the developer to enable them once there is code and a confirmed command.

If the developer approves hooks, copy the required hook scripts into `scripts/` or `<harness-dir>/hooks/` (unchanged — the adapter block is part of the script), create the harness's wiring from `hooks/settings-snippets.md`, verify event names and payload fields against the installed harness version, and document the enabled hooks in `<harness-dir>/hooks/README.md` (from `templates/.claude/hooks/README.md.template`, filling `{{HARNESS_NAME}}` and `{{HOOK_WIRING_FILE}}`).

**The Stop hook** (`questions.md` §9, item 2): copy `hooks/examples/on-stop.sh` to `<harness-dir>/hooks/` and wire it to the harness's stop event (`hooks/settings-snippets.md`, "Check before stopping"). Only Claude Code's stop event is verified. In another harness, verify the event first, or leave the hook out and record that only CI runs the check. Set `SDD_CHECK_ALL=1` only if the developer asked for lint and tests at local Stop.

**Approval by word** (`questions.md` §9, item 8) is the one mutating hook. If the developer enables it, do all of the following for each harness that supports it (Claude Code, Codex, Cursor):

- Copy `hooks/examples/approve-by-word/approve-by-word.sh` and wire it to the prompt-submit event (`hooks/settings-snippets.md`, "Approval by word").
- Add the nested-headless deny rules to every installed harness (next section).
- In the `AGENTS.md` approval policy (`{{HUMAN_APPROVAL_POLICY}}`), say that `approve <slug>` in the chat works.

If the developer declines, or the harness has no usable prompt event, the policy says to approve with `scripts/approve.sh <slug>` only, and agents offer only the command at the gate.

Prefer hooks for deterministic constraints such as:

- blocking implementation before spec approval;
- running validation after edits;
- preventing dangerous shell commands;
- validating task state transitions.

### CI check (optional)

Only if the developer chose it (`questions.md` §11.8):

- **GitHub Actions:** write `.github/workflows/sdd-check.yml` from `templates/ci/github/sdd-check.yml.template`. Confirm the current major version of `actions/checkout`.
- **GitLab CI:** write `.gitlab-ci.yml` from `templates/ci/gitlab/.gitlab-ci.yml.template`. If the file exists, show the developer the job and add only that.
- **Another host:** adapt from those two, and say that the result is untested. The job must run on every pull request with full git history, run `bash scripts/check.sh all`, and set `SDD_BASE_REF` to the target branch (for example `origin/main`) and make that ref available, because `check.sh` detects the target only on GitHub Actions and GitLab CI. The source branch must be checked out by name, or every commit must carry its `Unit:` line.

Fill the setup placeholder with the steps that install the toolchain of `scripts/run-*.sh`, or delete its line. In CI those scripts fail when the tool is missing; an unset or `TODO` command is still skipped. Never add a skip condition or a deploy secret. Record the host in `decisions/answers.md`, and the file in `scripts/protected-paths.txt` as below.

### Cloud instructions (optional)

Only if the developer uses cloud sessions or CI runs for SDD tasks (`questions.md` §22). Write `<harness-dir>/cloud-instructions.md` from `templates/cloud-instructions.md.template`:

- `{{DEFAULT_BRANCH}}`: the branch pull requests target.
- `{{CLOUD_OFF_LIMITS}}`: other areas a cloud run must not touch, one bullet each with its reason, or delete the line.
- `{{CLOUD_ALLOWED_OUTSIDE}}`: what a run may do outside the repository without asking, or delete it.
- Delete the installer notes at the top.

Then tell the developer where to paste it; you can't do it for them. In Claude Code: Project settings > General > Project instructions (at most 16,000 characters, checked 2026-12-30). A cloud session outside a project has no such field: paste it at the start of the task. For other harnesses, check their docs.

Recommend one repository per session. In Claude Code, the repository's hooks and deny rules load only then, and never in a Project thread. If CI (`questions.md` §11.8) was declined, say that nothing enforces the rules in those sessions (`reference/autonomy-policy.md` § What reaches which session).

### Protected paths and deny rules

Write `scripts/protected-paths.txt` from `scripts/protected-paths.txt.template`:

- Fill `{{HARNESS_PROTECTED_PATHS}}` with the block of every installed harness (`reference/harness-primitives.md`, "Protected paths and deny rules"). If hook scripts went into `scripts/` instead of `<harness-dir>/hooks/`, list them one by one.
- Fill `{{CODEOWNERS_PATH}}` and `{{CI_WORKFLOW_PATH}}` (`/.github/workflows/sdd-check.yml` or `/.gitlab-ci.yml`), or delete a line the project does not have.
- Fill `{{ACCEPTANCE_TEST_ROOT}}` with the acceptance-test root (`questions.md` §7) and keep its `[review-only]` tag.
- Append the extra paths from `questions.md` §11, in the same format. Never list secret files.

Then generate, from that list:

1. **CODEOWNERS**, when the developer chose a code host (`questions.md` §11). Use `templates/github/CODEOWNERS.template`: one line per entry, the pattern unchanged, followed by the owners. In an existing file, add these lines after the project's own rules, because the last matching line wins; `check.sh record` reports a later line that changes the owners of a protected path. Fill the high-risk block with the paths from `questions.md` §11.10, in the same pattern format, and keep both markers. If the developer named high-risk paths but has no code host, write a root `CODEOWNERS` anyway: `check.sh` reads the block from it.
2. **Deny rules for every installed harness**, as in the table: one path rule per entry without `[review-only]`, plus the fixed rules (discard, merge, publish/deploy, approve, local settings, secret reads). When the approval hook is installed in any harness, also add the nested-headless rules for each harness that has it, to every installed harness. For Claude Code, start from `templates/.claude/settings.json.template`, whose `deny` list holds the defaults. Write a "verify" cell only after checking it against the installed version. Otherwise record "deny rules: not available in `<harness>`".

**Write the deny rules last, in one edit per harness file, after every other file of the installation except the manifest.** They take effect at once and would block the rest of the installation: the hook scripts, the settings file, and `scripts/check.sh` itself. Ask the developer first (`questions.md` §11.5). If they decline, record it in `decisions/answers.md`. `check.sh record` then reports the missing rules as blocked on a human until someone adds them.

Phase 5 confirms the result: `scripts/check.sh record` must report no protected-paths drift.

### MCPs

Do not configure MCPs silently.

If the developer chooses MCPs, use `mcps/mcp-policy.md` and the relevant integration notes. The server definitions are the same in every harness; write them into the harness's config file (`.mcp.json` for Claude Code, `[mcp_servers.<name>]` in `.codex/config.toml` for Codex, `.cursor/mcp.json` for Cursor, the `mcp` block of `opencode.json` for OpenCode, `.agents/mcp_config.json` for Antigravity — see `reference/harness-primitives.md`). Never store credentials in any of them.

If no MCPs are selected, use local markdown/JSON storage:

- `tasks.json`
- `specs/<feature>/`
- `history.md`

## Phase 5 — Validate installation

After writing files:

1. Run `scripts/validate-sdd-structure.sh` if safe (or `scripts/validate-sdd-structure.ps1` on Windows-primary teams without bash/`jq`), with `SDD_HARNESS_DIR` set to the primary harness directory when it is not `.claude`.
2. Run `scripts/init.sh` if safe.
3. Run the configured test command if the developer approved running tests.
4. Verify all generated files have no unresolved placeholders (Markdown and HTML). Exceptions: (a) per-instance template files (`*.template` under any `templates/` directory) keep their `{{PLACEHOLDER}}` tokens by design — this covers the spec templates under `<harness-dir>/skills/sdd-workflow/templates/` and the git templates under `<harness-dir>/skills/git-discipline/templates/` (`validate-sdd-structure.sh` applies the same exemption); (b) `scripts/run-tests.sh`/`run-lint.sh`/`run-acceptance.sh` may keep an unresolved `{{TEST_COMMAND}}`/`{{LINT_COMMAND}}`/`{{ACCEPTANCE_COMMAND}}` on a greenfield repo where the command is intentionally unknown — the no-op guard treats that as "skip cleanly" (see "Test and lint scripts").
5. Verify the project `AGENTS.md` points to `<harness-dir>/skills/sdd-workflow/SKILL.md`, names the harness's skill invocation, and — when Claude Code is one of the harnesses — that `CLAUDE.md` is the import stub whose first line is `@AGENTS.md`.
6. Verify that task statuses in `tasks.json` match the configured state machine.
7. Verify the project map exists at the configured location and is linked from `AGENTS.md`, or that a TODO records that generation was deferred.
8. If the `run-and-verify` pack was selected, verify `<harness-dir>/skills/run-and-verify/SKILL.md` has no unresolved placeholders (unknown commands appear as explicit `TODO: ask the developer` entries), no invented commands, and no secret values — environment variables by name only.
9. Verify the installed harness is self-contained: no installed file links a kit-relative policy path. Grep `AGENTS.md`, `<harness-dir>/`, and `specs/` for `reference/` or `mcps/playwright-policy.md` references that are not prefixed with `<harness-dir>/` — every such link must resolve to a file vendored under `<harness-dir>/reference/` (see "Referenced policy files"). The harness must not depend on `sdd-onboarding-kit/` remaining in the repository.
10. Verify the renderer works: run `sh scripts/render-spec.sh` against a template-instantiated sample spec folder (or the first real spec) and confirm `specs/<feature-slug>/spec.html` is produced without errors (Windows without `sh`: `scripts/render-spec.ps1`); confirm the `.gitignore` entries for rendered HTML and `specs/**/feedback.md` exist (unless the developer chose to commit rendered HTML).
11. Verify `<harness-dir>/sdd-kit-manifest.json` exists, parses as JSON, records the kit version and the `harness` block, and covers the installed files (including copies in additional harness directories); verify `<harness-dir>/skills/sdd-update/SKILL.md` exists with no unresolved placeholders, and that `<harness-dir>/skills/bro/SKILL.md` and `<harness-dir>/skills/closing/SKILL.md` exist.
12. Run `scripts/check.sh record` and confirm it reports nothing about `scripts/protected-paths.txt`, deny rules or CODEOWNERS. A declined deny-rule step shows up here as blocked on a human; that is expected and recorded.
13. Prove that the enforcement works: run `bash <kit>/scripts/smoke-test.sh <project>` and show the developer its output. It copies the project to a temp folder, adds a made-up task there, and checks the exit codes of `check.sh`, the approval gate, `on-stop.sh` and the approval hook. It never changes the project and never prints an approval code. A `FAIL` line means a rule isn't enforced: fix the cause before finishing. A `skip` line names a hook that isn't installed: confirm that the developer declined it. The script calls the hooks directly, so it doesn't prove that the harness runs them. For the approval hook, step 14 does.
14. If the approval-by-word hook is enabled, prove it in a live session with a throwaway task in the target repository (a spec folder made from the templates, removed afterwards). The developer types the phrases; never pipe a payload into the hook yourself, because you would see the code:
    - `approve <slug>` blocks the message and shows a code;
    - `approve <slug> <code>` writes a record that `scripts/check.sh record` accepts;
    - an unknown slug, a wrong code, and a code reused after a spec edit are each blocked and write nothing.

    Then search the harness's transcript and prompt-history files for the code. Claude Code always saves it in the session transcript, so always add its `Read` rules (`reference/harness-primitives.md` § Protected paths and deny rules). For any other harness, if the code is there, add `Read` deny rules on those **files** (the session transcripts, the prompt-history file), never on the folder that also holds the harness's project memory, and report what you added. These rules guard against accidents only: a shell command can still read the files.
15. Run the structure validator with the harness directory set when it is not `.claude`: `SDD_HARNESS_DIR=<harness-dir> scripts/validate-sdd-structure.sh` (the PowerShell port takes the same variable). Verify that no installed file names a harness the project does not use, and that no installed file (other than per-harness tables) assumes one harness's commands.

## Phase 6 — Final onboarding summary

At the end, report:

- files created;
- files modified;
- the harness(es) installed for and their directories;
- hooks enabled or left disabled;
- the smoke test's result, with any check that was skipped and what couldn't be checked;
- MCPs configured or left unconfigured;
- project-specific commands detected;
- open TODOs;
- the branch-protection checklist for the project's code host (`templates/ci/branch-protection.md`), printed in full with the default branch filled in, for a human to apply. Never change host settings yourself. Say that until it is applied, nothing blocks a merge;
- the permission settings to turn on (`questions.md` §22.5–22.6), with the exact setting for each installed harness from `reference/autonomy-policy.md` § Permission posture. They are personal settings: the developer applies them, you never do. If the developer has old allow rules, point to § Stale allow rules;
- if cloud instructions were written: where to paste them, and that it must be repeated when the file changes;
- that sessions must start at the repository root: in Claude Code, deny rules and hooks are read from the folder the session starts in;
- the first command/prompt the developer should use to start an SDD task.

## Explicit non-goals

During onboarding, do not:

- implement a product feature;
- refactor the codebase;
- invent missing business requirements;
- enable external integrations without approval;
- run destructive commands;
- commit changes unless the developer explicitly asked for commits.

## Functional document intake

If the developer provides a functional document, treat it as source material, not as an approved spec.

Convert it into an SDD spec before implementation.

Never implement directly from a functional document unless the developer explicitly disables SDD for that task.

If the developer provides a functional document, product brief, ticket, PRD, user story, or informal feature description, read:

1. `skills/sdd-workflow/intake-from-functional-doc.md`
2. `skills/sdd-workflow/assumptions-policy.md`
3. `skills/sdd-workflow/open-questions-policy.md`
4. `templates/functional/functional-brief.md.template`
5. `templates/specs/assumptions.md.template`
6. `templates/specs/open-questions.md.template`
7. `templates/specs/acceptance-tests.md.template`

The agent must treat the functional document as source material, not as an approved implementation spec.

The agent must generate or update the SDD spec before implementation.