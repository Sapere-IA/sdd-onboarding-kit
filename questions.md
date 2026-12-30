# Required onboarding questions

The onboarding agent must use this file to ask the developer about project-specific SDD decisions. It applies to every supported harness (Claude Code, Codex CLI, Cursor, OpenCode, Antigravity); §0 records which one(s) the project uses.

Ask only unanswered questions. If the repository already provides a reliable answer, state the inferred answer and ask for confirmation only if the decision is risky. Keep onboarding concise: ask section by section (not question by question), batch inferred answers into a single confirmation list, and skip sections whose packs/features were not selected.

## Recommended defaults profile

Before walking the sections, offer the profile in one question: *"Apply the recommended defaults and only go through the questions where you want something different?"* The profile (full YAML in `instructions.md`, `Safe default profile`):

- **Local-first** — no external MCPs, no external CLIs required; everything works from local artifacts.
- **Human approval required** before implementation; reviewer required before `done`.
- **Documentation phase enabled** — a task is not `done` while required docs are pending.
- **Failure-learning proposals enabled**, but no memory write ever happens automatically — and never to global memory without explicit approval of the exact entry.
- **Playwright/browser testing disabled** unless a frontend is detected *and* the developer opts in (§18).
- **External MCPs disabled** unless explicitly opted in (§10).
- **Autonomy disabled** except documented read-only monitoring with explicit stop conditions (§22).
- **Git mutations require explicit permission** — no commit/push/merge unless asked (§8).
- **Automatic permission mode recommended**, and a sandbox when the machine holds sensitive data; the developer turns them on. The developer reviews and merges (§22).

If the developer accepts the profile, ask only: §0 harness (when not obvious from the environment), the §7 commands and worst failure (never inferable safely), §11 protected files, §1 SDD scope, and any section they flag as a deviation. Record the acceptance in `decisions/answers.md`.

## 0. Harness

The harness is the coding-agent product that runs the SDD workflow. The kit's files use the Claude Code layout as the reference; `reference/harness-primitives.md` maps it to every supported harness.

1. Which harness is running this onboarding? (Usually inferable from the environment — state it and confirm.)
   1. Claude Code (`.claude/`, `AGENTS.md` + `CLAUDE.md` import stub)
   2. OpenAI Codex CLI (`.codex/` for agents/hooks/config, `.agents/skills/`, `AGENTS.md`)
   3. Cursor (`.cursor/`, `AGENTS.md`)
   4. OpenCode (`.opencode/`, `AGENTS.md`)
   5. Google Antigravity (`.agents/`, `AGENTS.md`)
   6. Another harness — name it; the agent maps the concepts using the fallbacks in `reference/harness-primitives.md`.
2. Does the team use additional harnesses on this repository? (Default: none. Existing `.claude/`, `.codex/`, `.cursor/`, `.opencode/`, `.agents/` directories are hints — confirm, do not assume.) Each additional harness gets copies of the skills and agents in its own directory plus its own hook wiring and MCP config; `AGENTS.md`, specs, tasks, history, decisions and scripts are shared.
3. Which harness directory is primary (the one the manifest and validators treat as `<harness-dir>`)? (Default: the harness running the onboarding.)

Record the primary harness, its directory, and every additional harness directory in `decisions/answers.md` and in the manifest's `harness` block.

## 1. Scope of SDD

1. Should SDD apply to every feature, or only tasks explicitly marked with `sdd: true`?
2. Which kinds of tasks are too small for SDD? (Never a change to a protected or high-risk path: §11 decides those by path.)
3. Should bug fixes use the same SDD flow, a lighter flow, or no SDD?
4. Should documentation-only changes require specs?
5. Should emergency/hotfix work bypass SDD? If yes, how should it be marked?

## 2. Human approval policy

1. Is human approval mandatory before implementation?
2. Should the agent stop after creating `requirements.md`, `design.md`, and `tasks.md`?
3. Who approves specs: the current developer, a reviewer, or a team process?
4. Can the agent revise specs after feedback without resetting the task?
5. Should the agent be allowed to continue automatically after approval is recorded in `tasks.json`?

## 3. Requirements format

Choose one default format:

1. EARS: `When <trigger>, the system shall <response>`.
2. User stories with acceptance criteria.
3. Given/When/Then scenarios.
4. Plain numbered requirements.
5. Project-specific format.

Additional questions:

- Should every requirement map to at least one test?
- Should non-functional requirements be recorded separately?
- Should edge cases and error states be mandatory in every spec?

## 4. Design format

1. Should `design.md` include exact files/classes/functions to modify?
2. Should the agent propose alternatives before selecting a design?
3. Should architecture impacts be mandatory?
4. Should database/schema/API changes require an explicit migration section?
5. Should performance, security, accessibility or observability be mandatory sections?

## 4b. Spec rendering

The renderer needs no runtime (`scripts/render-spec.sh` plus `scripts/render-spec.ps1` for Windows), so there is nothing to choose. One question only:

1. Rendered HTML (`specs/<feature-slug>/spec.html`, `history.html`) is gitignored by default (markdown is the source of truth), as is review feedback (`specs/**/feedback.md`). Should rendered HTML be committed instead? (Only on explicit preference; record it in `decisions/answers.md`.)

## 5. Task format and storage

Where should task state live?

1. Local `tasks.json`.
2. Local Markdown board.
3. GitHub Issues.
4. Linear.
5. Jira.
6. Another tracker.

If using local storage:

- What task ID format should be used?
- Should task slugs be generated from titles?
- Should completed tasks move to `history.md`?

If using an external tracker:

- Should local specs still be created under `specs/`?
- Which statuses in the tracker map to SDD statuses?
- Should the agent update the external tracker automatically?

## 6. State machine

Default proposed statuses:

```text
pending → spec_draft → spec_ready → human_approved → in_progress → review → done
```

Questions:

1. Do you want these exact statuses?
2. Do you want a `rejected` status?
3. Do you want a `blocked` status?
4. Do you want `implemented` separate from `review`?
5. Who approves specs? Approval is a record written by `scripts/approve.sh`, run by a human or through the approval hook (`approve <slug>` in the chat); their `git config user.name` is recorded.

## 7. Tests and validation

1. What command runs all tests?
2. What command runs targeted tests?
3. What command runs lint?
4. What command runs typecheck?
5. What command runs formatting?
6. Should tests be written before implementation, during implementation, or after implementation?
7. Should reviewer reject code if no tests were added?
8. Should a task ever be marked `done` with failing tests?
9. Where do executable acceptance tests live? (Default: `tests/acceptance/`, or the project's end-to-end folder.) The agent writes them with the spec, before approval, and approval locks them. They need their own folder: it goes into `scripts/protected-paths.txt` as `[review-only]`.
10. Which kinds fit this project: end-to-end, property-based, old-versus-new comparison, API-level? With which tool?
11. What command runs acceptance tests when given file or folder paths? The command in 1 must leave that folder out, because the tests of a spec waiting for approval are expected to fail.
12. What is the worst failure a change could cause in this project? One sentence, for example "a customer sees another customer's data" or "an invoice is sent with a wrong total". Suggest one from the repository and confirm it. The reviewer looks for it first and always treats it as blocking.

## 8. Git policy

1. Should the agent create one branch per SDD feature?
2. What branch naming convention should be used? (Default: `<kind>/<task-id>-<slug>`, for example `feat/TASK-012-add-login`. `scripts/check.sh` finds the task from a branch that ends in `-<slug>`, or is `<kind>/<slug>`, when no commit names it. With another convention, the commits must.)
3. Should the agent commit after each task, after each spec, or only at the end?
4. Any commit message convention (types, issue references)? Commits for an SDD task always end with `Unit: <task id>`, because `scripts/check.sh` reads it to find the approved scope; this line is not optional.
5. Should the agent open pull requests?
6. Should the agent avoid git operations entirely unless explicitly requested?

## 9. Hooks

Ask before enabling hooks.

Potential hooks:

1. Block implementation before spec approval.
2. Check before stopping (`on-stop.sh` runs `scripts/check.sh`): the record checks always; the project's lint and tests too in remote sessions. Also run lint and tests at local Stop? (Default no: hooks run unsandboxed.)
3. Run tests or lint after every code edit (optional advisory; the Stop hook replaces it).
4. Prevent editing protected files.
5. Block destructive shell commands.
6. Validate task state transitions.
7. Notify when the agent is waiting for human approval.
8. Approval by word (`hooks/examples/approve-by-word/`): the developer approves by typing `approve <slug>` in the chat, then the one-time code the hook shows them. It is the only kit hook that writes project files: the approval record, plus a pending file in the temp directory. Default: recommended for Claude Code, Codex and Cursor. OpenCode and Antigravity have no usable prompt event, so there the developer approves with `scripts/approve.sh`. Enabling it also adds deny rules on starting a nested headless agent (`claude -p`, `codex exec`, …) to every installed harness.

Hook support depends on the harness (`reference/harness-primitives.md`): Claude Code and Codex share the same hook format; Cursor and Antigravity have their own `hooks.json`; OpenCode needs a small JavaScript plugin; other harnesses may have none, in which case the rules stay instruction-only. The kit's hook scripts work unchanged in every harness that has hooks; only the wiring differs (`hooks/settings-snippets.md`).

Questions:

- Which hooks should be enabled now?
- Which should remain as examples only?
- Should hooks fail closed or warn only?
- Does every development environment have bash and `jq` available (on Windows: Git Bash or WSL)? If not, should hooks fail open (warn and allow) or fail closed (block) when `jq` is missing?

Defaults: recommend 1, 2, 6 and 8. The Stop hook (2) is safe from the first day: locally it runs only the kit's own record check.

Default for hooks that run the project's tools (3, and lint and tests at local Stop): leave them disabled until the toolchain and sources exist. On a greenfield or plan-only repo they fire on every edit with nothing meaningful to run. The generated `run-tests.sh`/`run-lint.sh` no-op cleanly in that state, but the better default is to install these hooks disabled and enable them once there is code and a confirmed command.

## 10. MCPs

Ask before configuring MCPs.

Possible MCP integrations:

1. GitHub: issues, pull requests, repository metadata.
2. Linear: project/task management.
3. Jira: enterprise task management.
4. Notion/Confluence/Google Drive: documentation.
5. Memory: persistent decisions and architecture notes.
6. Database/schema explorer.
7. Monitoring/observability systems.

Questions:

- Which external systems should the agent access?
- Which harness config file should hold the MCP definitions (`.mcp.json`, `.codex/config.toml`, `.cursor/mcp.json`, `opencode.json`, `.agents/mcp_config.json`)? Default: the primary harness's file; additional harnesses get the same definitions in their own file.
- Are credentials already configured?
- Should MCPs be project-scoped or user-scoped?
- Should external content be treated as untrusted until reviewed?
- Where both a CLI and an MCP can do the job, should the agent prefer the
  narrow CLI call? (Default: yes — see `reference/cli-vs-mcp-policy.md`;
  remote-mutating CLI commands always need explicit per-action
  permission.)

## 11. Protected files and boundaries

`scripts/protected-paths.txt` already lists the files that decide what passes: the check, the approve command, approval records, hook scripts, harness settings, review instructions, CODEOWNERS, the CI workflow, and the acceptance-test root (as `[review-only]`). Deny rules and CODEOWNERS are generated from it (`reference/harness-primitives.md`, "Protected paths and deny rules").

1. Which other files must the agent never edit? These are added to the list, which gives them a deny rule and a CODEOWNERS line. Typical: migrations, infrastructure, deployment configs.
2. Which gitignored files hold secrets? They get `Read` deny rules only and stay off the list.
3. Which commands publish, deploy or delete data? They get command deny rules, next to the fixed discard, merge and approve rules.
4. Code host for CODEOWNERS: GitHub (`.github/CODEOWNERS`), GitLab (`CODEOWNERS` or `.gitlab/CODEOWNERS`), another host, or none? Who are the owners (users or teams)?
5. May the installer write the deny rules now? They are written last and take effect immediately. (Default: yes, for the harnesses whose rule format is verified.)
6. Should generated files be excluded from SDD review?
7. Should the agent avoid modifying public APIs without explicit approval?
8. Install the CI check? It runs `scripts/check.sh all` on every pull request, and it is the only layer that reaches every session. (Default: yes when the project has a code host.) For which host: GitHub Actions, GitLab CI, or another one, adapted from those two?
9. If yes: which toolchain and dependencies must the job install, and which services do the tests need? Never deploy secrets.
10. Which paths are high-risk: the agent may edit them, but a mistake there is expensive? Typical: authentication, payments, public API contracts, data deletion. Suggest them from the repository. They go into a marked block in CODEOWNERS (a root `CODEOWNERS` file works as a plain list when there is no code host). A change there always needs an approved spec and the adversarial second pass, however small it is. Files the agent must never edit belong in question 1 instead.
11. Does one person work alone on this repository, and does merging deploy? (Decides whether the branch rules can require an approval.) The installer prints the branch-protection checklist; a human applies it.

## 12. Documentation and history

1. Should every completed task append to `history.md`?
2. Where should architectural decisions be recorded? (Detailed in §17.)
3. Should specs remain permanently, or be archived after completion?
4. Should rejected design options be recorded? (Detailed in §17.)
5. Should the agent maintain a changelog?
6. Where should the project map live: `<harness-dir>/context/project-map.md`
   (default, harness-internal) or `docs/project-map.md` (visible in docs)?
7. Should the project map be generated during onboarding (default), or
   deferred as a recorded TODO?

## 13. Team conventions

1. What language should project docs use?
2. What coding style should the agent follow?
3. Are there naming conventions?
4. Are there testing conventions?
5. Are there review conventions?
6. Are there security or compliance rules?

## 14. Optional skill packs

The core skills (`sdd-workflow`, `sdd-update`, and the session skills
`bro` and `closing`) are always installed. The packs under
`skills/optional/` are installed only when selected (see
`skills/optional/README.md` for the full table):

`context-audit`, `project-map`, `run-and-verify`, `dependency-freshness`,
`git-discipline`, `decision-log`, `documentation-update`,
`failure-learning`, `ui-qa`, `spec-from-screenshot`, `goblin-mode`.

These eleven packs do not fit a single structured chooser capped at four
options. Present them as the four themed bundles in `skills/optional/README.md`
("Suggested themed bundles") — Verification, Git, decisions & autonomy,
Docs & knowledge, Context & visual intake — then install individual packs on
confirmation. Three packs overlap the always-on baseline (`documenter`
agent, generated project map, failure-learning proposals); name what each
adds before installing it (see the README's "Adds over the always-on
baseline" column).

Questions:

1. Which optional skill packs should be installed now? (Default: none.)
2. If the repository clearly indicates applicability (e.g. a frontend for
   `ui-qa`, frequent dependency changes for `dependency-freshness`),
   should the agent suggest those packs? (Suggest yes; install only on
   confirmation.)
4. `goblin-mode` is never suggested by the agent; install it only if the
   developer asks for it by name. If selected, confirm the three things it
   relaxes and record them in `decisions/answers.md`: invocation counts as
   spec approval, the agent pushes a feature branch and opens a PR without
   asking, and it marks the task `done` after its own review. Also confirm
   the bounds (3 fix attempts, no time cap) and that `AGENTS.md` names the
   branch convention and PR tooling.

## 15. Run and verify generation

Ask only if the `run-and-verify` pack was selected in §14. Inspect the
repository first (`package.json` scripts, `Makefile`, CI config, docs) and
present inferred answers for confirmation; ask only what is missing. Reuse
the §7 answers for test/lint/typecheck/format commands — do not re-ask.
Record anything unknown as `TODO: ask the developer`; never invent a
command.

1. What command starts the local dev server (or runs the project locally),
   and at what URL/port does it respond?
2. What command runs a targeted subset of tests (single file, single test,
   one package)?
3. What command builds the project, if a build step exists?
4. Which services must be running locally (database, queue, containers,
   emulators), and how are they started?
5. Which environment variables are required? Record names only — never
   values. Where are they documented (e.g. an `.env.example` file)?
6. How should UI behavior be verified (routes to open, expected visual
   state, manual checklist, screenshot comparison)?
7. How should API/CLI behavior be verified (example requests, expected
   responses, smoke commands)?

## 16. Dependency and API freshness

Should changes that touch external dependencies, SDKs, APIs, or framework
configuration require explicit verification against current documentation,
with the evidence recorded in the spec or review?

1. Yes for high-risk categories, advisory otherwise (default). High-risk:
   auth, payments, database migrations, cloud infrastructure, framework
   upgrades, security-sensitive code.
2. Yes for all external dependency/API changes.
3. Advisory only: recommend verification but never block on it.

Notes:

- Purely internal changes never require freshness evidence.
- This policy applies even if the `dependency-freshness` pack (§14) is not
  installed: the design template, spec-author rules, and reviewer checklist
  enforce it. The pack adds the step-by-step procedure.
- Record the chosen strictness in `decisions/answers.md`.

## 17. Decision logs and project memory

Durable decisions live in versioned files, not chat history.
`decisions/answers.md` always exists (it records the onboarding answers).
Beyond it, ask:

1. Should architectural decisions be recorded? Where?
   1. `decisions/architecture-decisions.md` (default when the
      `decision-log` pack is selected; created from the kit's template).
   2. `docs/adr/` — if the project already uses ADRs, keep using them in
      the project's existing format and numbering.
   3. Not recorded: decisions live only in specs and `history.md`.
2. Should rejected options/designs be recorded in
   `decisions/rejected-options.md`? (Default: yes when the pack is
   selected — rejected alternatives are what future sessions most often
   re-litigate.)
3. Should workflow decisions ("from now on, X") be recorded in
   `decisions/workflow-decisions.md`? (Default: yes when the pack is
   selected.)

Notes:

- The `decision-log` pack (§14) adds the proposal procedure; without it,
  decisions can still be recorded manually in the same files.
- Only significant decisions are logged — never trivial choices.
- Never log secrets or sensitive operational data.
- Record the chosen locations in `decisions/answers.md`.

## 18. Browser/UI testing with Playwright

```text
Does this project have a browser UI that the agent should be allowed to inspect with Playwright?
1. No browser UI.
2. Yes, add a browser-tester subagent with Playwright MCP scoped to that subagent.
3. Yes, document setup only; do not configure it.
4. Custom.
```

Notes:

- Default: option 1 for projects without a browser UI — nothing related
  to Playwright is installed, and the project is unaffected.
- If the repository clearly has a frontend, suggest option 2 (and the
  `ui-qa` pack from §14, which routes UI verification through the
  agent) — but install only on confirmation.
- Option 2 installs `agents/optional/browser-tester.md` with the
  Playwright MCP declared inline in the agent where the harness supports
  per-agent MCPs (Claude Code, Codex) — the main conversation never gets
  browser tools; elsewhere it goes into the harness MCP config with the
  same usage rules (see `mcps/playwright-policy.md`).
- Option 3 records the setup reference from `mcps/playwright-policy.md`
  in the project's docs without configuring anything.
- Credentials are never stored anywhere; test accounts preferred;
  explicit approval before any credential is used; no production
  destructive actions.
- Record the choice in `decisions/answers.md`.

## 19. Failure learning and memory scope

Memory rules come from `reference/memory-policy.md`: no memory write —
project or global — without explicit approval of the exact entry text.

1. Should the agent propose a reusable lesson after a meaningful mistake?
   (Default: yes — proposals only; the `failure-learning` pack from §14
   adds the procedure and the suggestion hook is separate, §9.)
2. Where should accepted lessons live? (Default: project memory —
   `decisions/failure-learnings.md`; global memory only when the
   developer explicitly approves that specific entry for all projects.)
3. May the agent ever write memory without showing the exact entry text
   first? (Default: no. This default should not be weakened.)

## 20. Documentation phase

1. Should the documentation phase be enabled — reviewer decides whether
   docs are required, documenter updates them, task is not `done` while
   required docs are pending? (Default: yes.)
2. Which documentation targets exist in this project (README, API docs,
   setup docs, changelog, ADRs, migration notes, user-facing docs)?
   Inferred from the repository; confirm the list.
3. For prototypes/solo projects: should the phase be relaxed to
   advisory? (Default: no; if relaxed, record it in
   `decisions/workflow-decisions.md`.)

## 21. Deep review

Policy: `reference/deep-review-policy.md`. Deep review supplements the
SDD reviewer; rungs 1–2 of the escalation ladder use included features
only.

1. Keep deep review recommended (not required) for the high-risk
   categories? High-risk paths (§11) always require the second pass.
   (Default: yes — recommended; the reviewer records which
   rungs ran.)
2. Should any category *require* the adversarial second pass (rung 2)
   instead of just recommending it? (Default: no; common stricter
   choice: auth/payments/migrations.)
3. May paid/limited review modes (cloud deep review, automated PR
   review) ever be used? (Default: only with explicit developer
   approval per invocation; never assumed available.)

## 22. Autonomy and permissions

Policy: `reference/autonomy-policy.md`. Autonomy is controlled
execution, not blanket permission; no autonomous workflow can advance
SDD state or mark work complete.

1. Are autonomous workflows (loops, goals, scheduled routines,
   background/headless runs) allowed at all? (Default: only documented
   read-only monitoring — CI watching, deployment status, repeated
   read-only verification — each with explicit stop conditions.)
2. Which monitoring use cases apply to this project, if any?
3. Any relaxation beyond read-only monitoring requires a recorded
   entry in `decisions/workflow-decisions.md` — who may approve it?
   (Default: the developer, per workflow.)
4. Will agents work on SDD tasks in cloud sessions or CI runs? (Default:
   no.) If yes, the installer writes `<harness-dir>/cloud-instructions.md`
   to paste into the cloud project. Ask also:
   - Is there anything they must not touch, besides the protected paths?
     Why?
   - What may they do outside the repository without asking? (Default:
     nothing.)
5. Which permission mode will the developers use? (Default: the automatic
   mode of each harness, where a classifier or a sandbox decides instead of
   a prompt for every action; never a full bypass. The setting per harness is
   in the policy, § Permission posture.) It is a personal setting: the
   installer recommends it in the final summary and doesn't write it.
6. Does the machine hold sensitive data or credentials, or will the agent
   read untrusted content? If yes, recommend the harness's sandbox, and say
   what it doesn't cover. (Default: no sandbox beyond what the harness turns
   on itself.) Ask; never open files to find out.
7. Who reviews the pull requests, and who merges them? (Default: the
   developer does both; an agent never merges.) If §11.11 says that one
   person works alone, state the default and confirm. The answer goes into
   the git policy in `AGENTS.md`.

## 23. Session recovery

Guidance: `reference/session-recovery.md`. The generated `AGENTS.md`
carries the standing rule (inspect durable artifacts after
resume/rewind/compaction; the artifact wins).

1. Keep the session-recovery rule in the project's `AGENTS.md`?
   (Default: yes.)
2. Should the pre-compact capture hook also be enabled to remind about
   durable artifacts before compaction? (Default: no — hooks are
   opt-in; decide in §9.)
