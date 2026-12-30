# Changelog

Kit versions are tracked in `VERSION` and tagged in git (`v<version>`). Each entry lists **Changes** (what is different in the kit) and **Migration** (what `/sdd-update` must do to bring an existing install up to date). The `sdd-update` skill reads the entries between the installed version and the latest, and executes the migration steps with developer approval.

## Unreleased

Work since the last release (v4.0.0 on branch `v4`). This is not a release yet: `sdd-update` skips this section, and `VERSION` stays at the last release until it is renamed.

### Changes

- Kit maintenance only; nothing is installed into projects. `HANDOFF.md` and an `AGENTS.md` section let the `closing` skill keep this repository's own session memory: a handoff, open decisions, and this Unreleased section.
- `reference/best-practices-guide.md`: the guide agreed with the research (RDD) kit after reviewing the article "Rethinking Claude Code best practices". It is the source of the planned v4.0.0 and is not installed into projects.
- `reference/best-practices-guide.md` updated to v6, agreed with the RDD kit on 2026-12-20: approval by word. A person approves by typing `approve <slug>` in the chat and confirming with a one-time code that only they see; a prompt-submit hook runs the same approve script. It is two-step because prompt hooks also fire on prompts no human typed (scheduled tasks, loops, subagent reports, other sessions). Planned for v4.0.0 in Claude Code, Codex and Cursor.
- v4.0.0 work started. New `scripts/approve.sh <slug> [--kind human|pre-authorized] [--scope GLOB] [--via command|prompt]`, run only by a human: it appends a record (kind, unit, gate, approver, time, via, hashes, scope) to `specs/<slug>/approval.json`. New `scripts/sdd-bar.sh` holds the one implementation of the bar files, the normalized SHA-256 and the scope rules; `check.sh` and the approval hook will source it too. bash only (Git Bash or WSL on Windows), with no `.ps1` twin, so hashing has one implementation. Not wired into installs yet.
- Spec templates: `design.md` § Files to change and § Documentation targets are now read as the approved scope (a path in backticks per row or line). `acceptance-tests.md` gains § Executable tests, the hashed test files, and drops the duplicate `Location` field. Documented in `spec-format.md` § The bar, scope and approval record.
- Approval moves out of `tasks.json`. The task's `approval` object and `scope` array are gone from the template; `human_approved` now mirrors a record in `specs/<slug>/approval.json`, and `task-state-machine.md` § Approval is the one place that defines the gate. Agents never write the record. At the gate they end with "To approve: type `approve <slug>` here, or run `scripts/approve.sh <slug>` in a terminal." A feedback file with `verdict: approve` is no longer approval: the agent applies only its `accept` items, deletes it and prints that line. Updated: workflow, spec-author, leader, implementer, `closing`, `usage-prompts.md`, `questions.md`, the `AGENTS.md` template, the validators (`.sh` and `.ps1`: an approved-or-later task needs a non-empty `approval.json`), and the spec-drift hook (scope from the latest record).
- goblin-mode runs only on a `pre-authorized` record the developer writes (`scripts/approve.sh <slug> --kind pre-authorized`), and never writes approval itself. If the spec existed at pre-authorization, it is hashed and the run can't change it. With no argument, the skill takes the single pre-authorized task that isn't done, or asks. `approve.sh --kind pre-authorized` now requires the task in `tasks.json` and defaults its scope to `/**`, as the guide says.
- New `scripts/check.sh [record|all] [--base REF]`. `record` (no project code) runs the structure validator, checks that every task with work, or approved and not done, has an approval record whose hashes still match the spec, that changed files stay inside the approved scope, that every `REQ-…` is named in `acceptance-tests.md`, and that no `{{PLACEHOLDER}}` is left. `all` adds the project's `scripts/run-{lint,tests,build,acceptance}.sh` that exist. Exit 0 pass, 1 agent-fixable, 3 blocked on a human (3 wins). In CI it diffs against the PR/MR base and finds tasks by `Unit:` trailers or the branch name; locally it checks uncommitted changes against the active tasks. Specs, `tasks.json`, `history.md`, `decisions/`, `AGENTS.md`/`CLAUDE.md` and listed acceptance tests are never "work". Tasks already `done` before the change are skipped, so tasks finished before records existed don't fail.
- New Stop hook `hooks/examples/on-stop.sh`: runs `check.sh record` (`all` remotely or with `SDD_CHECK_ALL=1`); exit 1 sends the agent back (exit 2) at most 3 times per session, exit 3 lets it stop with a message to the developer. Claude Code wiring in `settings-snippets.md`; other harnesses marked verify.
- `block-implementation-before-approval.sh` allows implementation once an active task has an approval record, instead of blocking while any task is unapproved. `run-tests-after-edit.sh` is demoted to an optional advisory example; the Stop hook replaces it. The validators no longer require records for `done` tasks, and skip their approval check when `check.sh` runs them.
- Protected paths. New `scripts/protected-paths.txt.template` lists the files that decide what passes, as root-anchored globs; acceptance tests are tagged `[review-only]`. Deny rules and CODEOWNERS (new `templates/github/CODEOWNERS.template`) are generated from it. The settings template now carries the default deny rules: `Edit(<glob>)` per entry, plus `Bash` rules for discard, merge and `*approve.sh*`. `check.sh record` checks the list's format, the CODEOWNERS lines and the Claude Code deny rules; a drift is blocked on a human (exit 3). A pre-authorized `/**` scope reads the protected paths through the same parser. `reference/harness-primitives.md` § Protected paths and deny rules has the per-harness table (non-Claude Code cells: verify). The installer fills the list, asks the new `questions.md` §11 questions, and writes deny rules last, in one edit.

- Approval by word. New hook `hooks/examples/approve-by-word/`, the first mutating hook the kit ships (off by default, offered by the installer). `approve <slug>` or `pre-authorize <slug>`, typed as the whole message, is blocked, and only the developer sees the spec's title and requirements, the scope, short hashes and a one-time code. `approve <slug> <code>` (same chat, within 10 minutes, at most 3 wrong codes, spec unchanged since step 1) runs `scripts/approve.sh --via prompt` and passes the record to the agent. Near misses of up to three words are blocked with the right phrase. It writes only `approval.json`, through the script, and a temp pending file holding the code's hash. Wired for Claude Code and Codex (`UserPromptSubmit`) and Cursor (`beforeSubmitPrompt`); OpenCode and Antigravity approve with the command. `approve.sh` gains `--dry-run`, which the hook uses so validation and hashing stay in one place. Installing the hook adds deny rules on nested headless runs (`claude -p`, `codex exec`, Cursor's CLI: verify) and on running the hook script directly. The installer asks about it in `questions.md` §9, and the developer proves it in Phase 5. The review page footer shows a copyable `approve <slug>`, and picking Approve explains that the button doesn't approve.
- Approval by word tested live in Claude Code 2.1.358. The one-time code never reaches the model before it is spent, but Claude Code saves the step-1 message, code included, in the session transcript. The installer now always adds `Read` deny rules on the transcripts and the prompt history with this hook; the README no longer claims the code stays out of them.
- Spec documents no longer carry `status` or `human_approval` in their frontmatter. `requirements.md` and `design.md` are hashed at approval, so an approved spec kept saying `spec_draft` / `pending`. The status lives in `tasks.json`, the approval in `approval.json`.
- Claude Code hook snippets use the exec form (`"command": "bash"`, `"args": ["${CLAUDE_PROJECT_DIR}/…"]`): independent of the current directory, safe with spaces, no executable bit needed.
- `Unit: <task id>` commit trailer: the line `check.sh` reads to find a change's approved scope. It replaces `Task: <id> (<slug>)` in the commit template and is a fixed rule in the `AGENTS.md` template, so projects without the `git-discipline` pack get it too. The default branch name is `<kind>/<task-id>-<slug>`, the fallback when no commit has the line.
- Optional CI check. `templates/ci/github/sdd-check.yml.template` and `templates/ci/gitlab/.gitlab-ci.yml.template` run `scripts/check.sh all` on every pull or merge request, with no skip condition and no deploy secrets; other hosts are adapted from them. `templates/ci/branch-protection.md` is the checklist the installer prints for a human to apply, with variants for working alone and for GitLab Free. New questions in `questions.md` §11.
- `run-tests.sh` and `run-lint.sh` fail in CI when their tool is not installed, instead of skipping with exit 0. Local runs still skip.
- Executable acceptance tests. The spec author writes them with the spec, under the project's acceptance-test root, runs them, and records in `acceptance-tests.md` § Executable tests which fail today and why. The implementer makes them pass and never edits them. `acceptance-tests.md` is now listed as a required spec file everywhere, because `approve.sh` already refused a spec without it.
- New `scripts/run-acceptance.sh.template`. `check.sh all` passes it the test paths of tasks in progress, in review or done; the tests of a spec waiting for approval are expected to fail and don't run. The project's normal test command must leave the acceptance-test root out.
- `block-implementation-before-approval.sh` lets the agent write under the `[review-only]` paths of `scripts/protected-paths.txt` before approval.
- `leader` and `reviewer` are read-only in every harness. In Claude Code they lose `Edit` and `Write` (`leader` also loses `Bash`, which it never needed). The reviewer returns a report; the main conversation saves it unchanged as `review.md` and updates the task fields, `tasks.md` and `history.md` (`workflow.md` §§ 7–9), and the implementer fixes the findings. The documenter leaves `documentation_status` at `pending` until the reviewer's re-check passes.
- Review rules (`review-checklist.md` § How to review): the project's worst failure is named and always blocking; claims about behavior cite `file:line` or command output; repeated problems are one finding; lockfiles, generated code and what configured checks already report are skipped; at most 5 nits, which no longer hold up `done`; a second pass tries to disprove each finding. One round: a full review, the fixes, one re-review of what changed, then the developer decides. goblin-mode follows it: a blocking finding still open after the re-review stops the run, instead of up to 3 attempts. New `questions.md` §7 question fills `{{WORST_FAILURE}}`.
- Risk tiers come from paths, not from the agent's judgment. A marked block in CODEOWNERS (`# sdd high-risk: begin` / `end`) lists paths where SDD can't be skipped and the adversarial second pass is required. `check.sh record` reports a high-risk change without a task as blocked on a human (exit 3), and a malformed block too. goblin-mode refuses tasks that touch these paths. New `questions.md` §11.10.
- `check.sh` no longer skips a task because it is `done`. A task that became `done` in the change gets every check (record, hashes, scope, traceability); before, marking it `done` turned them off, and the normal flow does that before the pull request. A task already `done` on the target branch is still skipped, so tasks finished before records existed don't fail, but naming it for new work is blocked on a human: reopen it or use another task. Local runs also count tasks in `review` when they look for the active tasks.
- `failure-learning` gains a periodic pass: every few weeks it groups repeated review findings and reverts by root cause and proposes at most 5 checks, using the first that works of a test, a lint rule, a record-check rule (a protected or high-risk path) or one review line. The developer picks, and applies the lines in protected files. `review-checklist.md` gains an "Also look for" slot for those lines, and `closing` suggests the pass when the last one is over 4 weeks old.

### Migration

None.

## 3.2.0 — 2026-10-28

### Changes

- **`/closing` finishes the job.** Invoking `closing` is now the developer's approval to update project memory, commit the session's work and push it, so "do the /closing" is enough: no follow-up question about committing, pushing or memory. It follows the project's git policy (branch rules, message convention, hooks never bypassed), stages only the session's files (secrets, large generated files and pre-existing unrelated changes are left out and listed), never force-pushes, stashes, resets, rebases or pulls on its own, and stops with a reason if the policy forbids committing on the current branch or the push is rejected. The report ends with `✓ Safe to close the session.` or `✗ Not safe to close yet: <reason>`. `no push` / `no commit` in the invocation stop earlier.
- **Memory policy.** New "Closing" section: the invocation counts as the standing choice "project memory only"; entries are written and their exact text listed in the report. Global memory still needs an explicit yes. `goblin-mode` keeps proposing memory instead of writing it and uses its own push/PR step instead of `closing` steps 7–8.
- `usage-prompts.md`, `README.md`, `DOCUMENTATION.html` and the `AGENTS.md` template describe the new behavior.

### Migration (from 3.1.0)

Each step with developer approval:

1. Refresh `<harness-dir>/skills/closing/SKILL.md` in every harness directory (re-apply the `reference/` link rewrites to the vendored copies).
2. If `memory-policy.md` is vendored under `<harness-dir>/reference/`, refresh it; if `goblin-mode` is installed, refresh its `SKILL.md`.
3. Update the `closing` line in the project's `AGENTS.md` "Session skills" section to the template's wording.

## 3.1.0 — 2026-10-10

### Changes

- **New optional pack: `goblin-mode`.** Runs one SDD task unattended, start to pushed: the invocation is recorded in `tasks.json` as the developer's in-advance approval (with a note that the spec was not human-reviewed), then spec, implementation, reviewer, documenter, `done`, `history.md`, the `closing` handoff, commits on a feature branch, push and one pull request — with no question to the developer until the final report. It declares a goal condition the harness's persistence feature can check (`/goal` on Claude Code; single pass elsewhere), bounds (3 consecutive fix attempts per failure, immediate stop on hook or permission denial), and a "deciding alone" rule: how-to-build open questions and assumptions are resolved conservatively and recorded as auto-decided; questions about protected areas, data loss, public contracts, security or money stop the run. Never merges, force-pushes, touches the default or protected branches, writes memory or decision logs (propose-only), or disables a hook. An early stop leaves WIP committed on the branch and a `## Resume here` handoff.
- **Autonomy policy: recorded exception.** `reference/autonomy-policy.md` gains a "Recorded exception: goblin-mode" section scoping the only sanctioned way to reach `done` and a pushed branch without a human checkpoint. Installing the pack is the recorded decision the policy requires.
- **Onboarding.** `questions.md` §14 lists eleven packs; the agent never suggests `goblin-mode` (install only when asked by name) and, if selected, confirms what it relaxes and records it in `decisions/answers.md`. The "Git & decisions" bundle is now "Git, decisions & autonomy". `skills/optional/README.md`, `README.md` and `DOCUMENTATION.html` updated.

### Migration (from 3.0.0)

Nothing is required. Optional steps, each with approval:

1. If `autonomy-policy.md` was vendored under `<harness-dir>/reference/`, refresh it from the kit.
2. If the developer asks for `goblin-mode`, copy `skills/optional/goblin-mode/SKILL.md` to `<harness-dir>/skills/goblin-mode/SKILL.md` in every harness directory, add it by name to the installed-skills list in `AGENTS.md`, make sure the git policy names the branch convention, default branch and PR tooling, and record the selection and the three relaxed items in `decisions/answers.md` (and `decisions/workflow-decisions.md` if the `decision-log` pack is installed).

## 3.0.0 — 2026-10-06

### Changes

- **One interactive page per spec.** `scripts/render-spec.sh specs/<feature-slug>/` writes a single `spec.html`. It opens on an overview: "At a glance" (the requirements summary), counts, and "Needs your decision" (open questions and pending assumptions). Each document has its own tab, `##` sections collapse, and empty `None.` sections shrink to one line. ID chips link to their definitions, and the page prints cleanly. The 2.x per-document `.html` pages are gone.
- **Review in the page, hand back a file.** Every item with an ID (requirement rows, `Q`/`A`/`AT` cards, timeline tasks) gets Accept / Change / Reject / Answer / Comment controls. The developer approves the spec or requests changes, can add a general note, and then saves `feedback.md` (a save dialog, or a `<feature-slug>.feedback.md` download) or copies it into the chat. The agent applies it to the markdown, re-renders and deletes the file (`spec-format.md` § Feedback file). An approving feedback file with no change or reject items counts as the developer's approval. In-progress feedback is kept in the browser's localStorage.
- **No Node or Python needed.** `render-spec.mjs` and `render_spec.py` are removed. The markdown is embedded verbatim and rendered in the browser by `spec.js`. The bundler is POSIX `sh` (`scripts/render-spec.sh`), with a PowerShell port for Windows (`scripts/render-spec.ps1`). The renderer-runtime onboarding question is gone. The markdown conventions are unchanged, so 2.x specs render as they are.
- **New design.** The Sapere IA palette (paper / ink / lime / coral; Instrument Sans + JetBrains Mono). Light by default; it follows the OS dark mode and has a toggle. It works at phone width. `README.html` and `DOCUMENTATION.html` use the same design and are shorter.
- **Concise specs.** `spec-format.md` sets budgets: a Summary of at most 3 sentences, one sentence per item, a design section that fits on one screen, about 8 tasks or fewer, and a whole spec readable in about 5 minutes. The spec templates went from roughly 1,000 to roughly 300 lines: sections were merged, rarely used ones are optional, and coverage matrices and checklists that duplicated other files were removed. Acceptance-test cards use Requirements / Given / When / Then. `review.md` starts with its Decision.
- **New core skills.** `bro` re-explains your previous message, or a given text, file, spec ID or term, in plain language and in at most about 150 words. `closing` is an end-of-session audit: it checks that tasks, specs, decisions, history and memory match what happened, writes a `## Resume here` handoff in `history.md`, runs a cold-start test, and asks before committing.

### Migration (from 2.x)

Run with developer approval, per step (`sdd-update` § 2.x → 3.0.0 has the details).

1. Remove `scripts/render-spec.mjs` / `scripts/render_spec.py`. Install `scripts/render-spec.sh` and `scripts/render-spec.ps1`.
2. Refresh `<harness-dir>/skills/sdd-workflow/templates/` (`spec-shell.html.template`, `spec.css`, `spec.js`, and the trimmed `*.md.template` files), plus `spec-format.md`, `workflow.md`, `review-checklist.md`, `task-state-machine.md`, `SKILL.md` and the agents. Preserve project adaptations. The new renderer refuses a pre-3.0 shell template.
3. Delete the per-document rendered `.html` files under `specs/` and re-render each spec folder into `spec.html`.
4. Add `specs/**/feedback.md` to `.gitignore`.
5. Install the `bro` and `closing` skills into every harness directory.
6. Update `AGENTS.md`: the render command (`sh scripts/render-spec.sh specs/<feature-slug>/`), the feedback flow line, and the "Session skills" section.
7. Existing specs need no rewrite. Apply the new budgets the next time a spec is revised.

## 2.1.0 — 2026-09-27

### Changes

- **Multi-harness support.** The kit installs the same SDD harness under Claude Code, OpenAI Codex CLI, Cursor, OpenCode and Google Antigravity (and, with documented fallbacks, any other coding-agent harness). The Claude Code layout (`.claude/`) stays the kit's *reference layout*; `reference/harness-primitives.md` (renamed from `claude-code-primitives.md`) maps every concept — instruction file, skills, subagents, hooks, MCP config, invocation, compaction — to each harness, with fallbacks when a harness lacks one (roles played by the main conversation, skills read on demand, hooks instruction-only). `questions.md` §0 records the harness(es); `instructions.md`, `output-project-structure.md` and the validators speak in terms of `<harness-dir>`.
- **`AGENTS.md` is the canonical project instruction file.** `templates/CLAUDE.md.template` became `templates/AGENTS.md.template` (harness-neutral wording, new placeholders `{{HARNESS_DIR}}`, `{{SKILL_INVOCATION}}`, `{{CONTEXT_COMMANDS}}`, `{{HARNESS_NOTES}}`); a new two-line `templates/CLAUDE.md.template` (`@AGENTS.md` import) is generated only when Claude Code is one of the harnesses. The kit's own root has the same pair.
- **Harness-neutral hook scripts.** Every example hook starts with an identical adapter block that reads the payloads of Claude Code, Codex, Cursor and Antigravity (or explicit `SDD_HOOK_*` variables / a path argument) and emits block/advisory output per `SDD_HOOK_OUTPUT` (`exit`, `cursor`, `antigravity`, `plain`). `hooks/hooks-policy.md` documents the contract; `hooks/settings-snippets.md` carries wiring for `.claude/settings.json`, `.codex/hooks.json`, `.cursor/hooks.json`, `.agents/hooks.json` and an OpenCode plugin. Spec/harness allowlists in the guards now cover every harness directory and `AGENTS.md`.
- **Validators and scripts.** `validate-sdd-structure.sh`/`.ps1` and `init.sh` take `SDD_HARNESS_DIR` (default `.claude`), `SDD_SKILLS_DIR` (Codex: `.agents/skills`) and `SDD_PROJECT_DIR`; they accept `AGENTS.md` (or a legacy `CLAUDE.md`), require `CLAUDE.md` to be the import stub when both exist, and accept Codex `.toml` agents.
- **Manifest and update skill.** `sdd-kit-manifest.json` gains a `harness` block (primary harness, directory, instruction files, additional harness directories); `sdd-update` refreshes every harness directory listed there and treats a manifest without the block as a Claude Code install.
- **Wording pass.** Agents, skills, templates, policies and MCP notes no longer assume Claude Code: "Claude" → "the agent", `CLAUDE.md` → `AGENTS.md`, `.claude/...` paths → the harness directory or "this skill's folder"; harness-specific commands appear only in per-harness tables (`reference/context-economy.md`, `reference/memory-policy.md`, `reference/session-recovery.md`, `reference/autonomy-policy.md`).

### Migration (for installs made before 2.1.0)

Run with developer approval, per step. Existing Claude Code installs keep working unchanged; these steps are what make the install shareable with other harnesses.

1. **Create `AGENTS.md` from `CLAUDE.md`**: move the whole content of the project `CLAUDE.md` into `AGENTS.md`, apply the template's wording changes (`templates/AGENTS.md.template`: "Roles (subagents)" section, harness-neutral skill invocation, "Harness updates" pointing at the `sdd-update` skill), then replace `CLAUDE.md` with the two-line stub from `templates/CLAUDE.md.template` (`@AGENTS.md`). Claude Code deduplicates the import, so nothing loads twice.
2. **Refresh the hook scripts** installed by onboarding from `hooks/examples/` (the adapter block is new; project logic below it is unchanged apart from the harness-directory allowlists). Existing `.claude/settings.json` wiring keeps working: the default output mode is Claude Code's.
3. **Refresh the validators**: overwrite `scripts/validate-sdd-structure.sh` / `.ps1` and `scripts/init.sh` from the kit.
4. **Refresh the skills and agents** (wording only): update `<harness-dir>/skills/sdd-workflow/*`, installed optional packs, `sdd-update`, and the agents from the kit, preserving project adaptations; rewrite any `.claude/skills/...` path inside them to the harness-relative form the kit now uses.
5. **Vendored policies**: if `context-economy.md`, `memory-policy.md`, `autonomy-policy.md` or `deep-review-policy.md` were vendored under `<harness-dir>/reference/`, refresh them from the kit.
6. **Add the `harness` block to the manifest**: `{"primary": "claude-code", "dir": ".claude", "instruction_files": ["AGENTS.md", "CLAUDE.md"], "additional": []}` for an existing Claude Code install; record the answer to `questions.md` §0 in `decisions/answers.md` (new "Harness" section from `decisions/answers.template.md`).
7. **Optional — add another harness**: run the onboarding's Phase 4 for that harness only (skills and agents copied into its directory in its format, hook wiring, MCP config), add it to the manifest's `harness.additional`, and note it in `decisions/answers.md`. `AGENTS.md`, specs, tasks, history, decisions and scripts are shared as-is.

## 2.0.1 — 2026-07-22

### Changes

- **Renderer: dotted and hyphenated task/spec IDs render as chips.** `ID_TOKEN`, `REQ_ROW`, the timeline-chip matcher and the chip-variant map in both renderers now accept IDs with a hyphen after the letter prefix and dotted numeric segments (`T-4.35.12`, `SPEC-4.35`), which previously rendered as plain text. Both renderers remain output-equivalent.

### Migration (for installs made before 2.0.1)

1. **Re-copy the renderer**: overwrite `scripts/render-spec.mjs` (or `scripts/render_spec.py`) from the kit. No other file changed.

## 2.0.0 — 2026-07-22

### Changes

- **Markdown-source specs.** All LLM-written documents (per-feature specs, `history`, `architecture`, `conventions`, functional briefs) are now markdown with YAML frontmatter — the single source of truth. Styled HTML is a rendered, gitignored artifact produced by a zero-dependency renderer (`scripts/render-spec.mjs` for Node projects or `scripts/render_spec.py` for Python projects, feature-identical). Conventions (requirement rows, verdict markers, task status markers, cards): `skills/sdd-workflow/spec-format.md`. The old `.html.template` spec templates are gone; templates are `.md.template` plus rendering assets (`spec-shell.html.template`, `spec.css`, `spec.js`). `spec.css`/`spec.js` are no longer copied into feature folders — the renderer inlines them.
- **Conciseness and no-duplication policy.** Each spec file owns one content type; everything else references by ID. Duplicated or padded content is a review finding (review checklist §1b). Templates were slimmed accordingly.
- **Self-update mechanism.** The kit is versioned (`VERSION`, git tags, this changelog). Onboarding always installs `.claude/skills/sdd-update/SKILL.md` and writes `.claude/sdd-kit-manifest.json` (kit version + per-file source/installed hashes + adapted flag) as the last generation step.

### Migration (for installs made before 2.0.0)

Run with developer approval, per step:

1. **Install the renderer**: copy `scripts/render-spec.mjs` (Node projects) or `scripts/render_spec.py` (Python projects) into `scripts/`; ask which if ambiguous.
2. **Refresh the sdd-workflow skill**: update `spec-format.md`, `workflow.md`, `review-checklist.md`, `examples.md`, `assumptions-policy.md`, `open-questions-policy.md` and the agents (`spec-author`, `implementer`, `reviewer`) from the kit, preserving project-specific adaptations (commands, paths, policies from `decisions/answers.md`).
3. **Replace the spec templates**: delete `.claude/skills/sdd-workflow/templates/*.html.template`; install the `.md.template` set plus `spec-shell.html.template`; keep `spec.css`/`spec.js` (take the kit's updated `spec.css` — it adds `td.pending`).
4. **Convert existing spec HTML to markdown**: for each `specs/<slug>/*.html` (and `history.html`, plus generated `architecture`/`conventions` docs), rewrite the content as the equivalent `.md` per `spec-format.md` — frontmatter from the header meta-table, requirement rows from `.req-row` divs, timeline items from `.task-item` elements (status class → `[x]`/`[>]`/`[!]`), verdict cells from `td` classes, cards from `.card` divs. While converting, apply the conciseness policy: collapse non-applicable boilerplate sections to one line and replace restated content with ID references. Then delete the old HTML, render the new markdown, and have the developer spot-check one rendered spec before deleting the rest.
5. **Gitignore rendered artifacts**: add `specs/**/*.html` and `history.html` (plus rendered architecture/conventions siblings) to `.gitignore`; `git rm --cached` any previously committed rendered HTML.
6. **Update `CLAUDE.md`** references: spec file names to `.md`, `history.html` → `history.md`, add the render command and the `/sdd-update` mention.
7. **Update hooks** if installed: refresh `block-implementation-before-approval.sh`, `validate-spec-before-status-change.sh`, `spec-drift.sh`, and `validate-sdd-structure.sh`/`.ps1` from the kit (they now check `.md` spec files).
8. **Write the manifest**: create `.claude/sdd-kit-manifest.json` per `templates/sdd-kit-manifest.schema.md` reflecting the updated install.
