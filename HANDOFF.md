# Handoff

Session state for working **on this kit**, not for projects that install it. The `closing` skill replaces the "Resume here" section below on each close.

## Resume here

- **Updated:** 2026-12-30 (branch `v4`)
- **Current work:** v4.0.0, "enforcement in the setup" (plan in `todolist.md`, source `reference/best-practices-guide.md` GUIDE v6). What is done is in `CHANGELOG.md` § Unreleased. This session: read-only `leader` and `reviewer`, the review rules (worst failure, evidence, second pass, one round), path-based risk tiers, and `check.sh` now checks tasks that became `done` in the change.
- **Next action:** `todolist.md` § Roles and review, last item: `skills/optional/failure-learning/` gains a periodic pass that turns repeated review findings and reverts into a test, a lint rule, a record-check rule, or one review-instruction line if nothing else can catch them (GUIDE §7). Then § Instruction file, § Autonomy, and § Migration. If `todolist.md` is missing (it is local), the open work is GUIDE §§3, 4, 7 (last bullet), 8, 10 and 12 plus the list below.
- **Before release (must):** install wiring for `approve.sh`, `sdd-bar.sh`, `check.sh`, `on-stop.sh` (`instructions.md`, `output-project-structure.md`, validator file lists); the 3.x → 4.0.0 migration in `sdd-update` (without it an updated 3.x project loses its gate), which must also cover: the CI guard in installed `run-tests.sh` / `run-lint.sh`, the new `run-acceptance.sh`, moving acceptance tests out of the normal test command, `Unit:` replacing `Task:` in commits, the `leader`/`reviewer` frontmatter and role bodies, asking for the worst failure (`review-checklist.md`), and asking for high-risk paths (marked CODEOWNERS block); `specs/example-feature/` still lacks § Executable tests and `approval.json`.
- **Not tested for real:** the read-only roles, the review rules and the adversarial pass with an agent; the CI templates (simulated with clones only; never run on GitHub or GitLab); a spec drafted by an agent under the new acceptance-test rules; approval by word in Codex and Cursor; `validate-sdd-structure.ps1` (no `pwsh` here). `check.sh` was tested with throwaway repositories only; those scripts are not in the repo.
- **Known limits:** a pull request that names no task passes `check.sh` as non-SDD work unless it touches a high-risk path. The required adversarial pass is a note in `check.sh`, not verified.
- **Blockers / waiting on:** RDD's reply in `../rdd-sdd-chat/sdd-approve-entry-point/` (01-sdd.md, `Status: OPEN`; no reply on 2026-12-30) on dropping the `approve.ps1` twin. It affects only the guide's wording.
- **For the next RDD exchange:** the guide says deny rules are `Edit`/`Write` rules (only `Edit` works in Claude Code), and that the one-time code never leaves the human's screen (Claude Code saves it in the transcript). Also tell them about the `# sdd high-risk: begin` / `end` markers in CODEOWNERS, and that a unit finished in the change must still be checked.
- **Uncommitted work:** none.
- **Notes:** exchanges with the RDD kit happen in the sibling folder `../rdd-sdd-chat/` (numbered turn files, `.tmp` then `mv`, `Status: OPEN|AGREE`); it is local and not in either repository. v3.2.0 is the latest release. Scratch tests should build a fresh repo per scenario. The shell here is zsh: it doesn't split `$var` into words and it fails on unmatched globs, so run test scripts with `bash`. CI's placeholder check also reads the local `todolist.md` when run here, so don't write literal tokens in it.

## Decisions

Open: none.

Settled:

- 2026-12-30: `leader` also loses `Bash`: it only reads state, and the OpenCode mapping already denied it. `reviewer` keeps it to run checks.
- 2026-12-30: The reviewer never fixes findings, not even small ones: the implementer does, and the main conversation saves the report unchanged.
- 2026-12-30: One review round everywhere: a blocking finding still open after the re-review goes to the developer, and stops goblin-mode. Failing validation and docs gaps keep 3 attempts.
- 2026-12-30: `check.sh` checks a task that became `done` in the change; only tasks already `done` at the merge base are skipped, and they can't cover new work. This replaces the 2026-12-21 rule that `done` tasks are never checked; the migration still never backfills records.
- 2026-12-30: High-risk paths live in a marked block in CODEOWNERS, not in `protected-paths.txt`, as the guide says: agents may edit them, but only through an approved task.
- 2026-12-30: `check.sh all` runs acceptance tests only for tasks in progress, in review or done. Tests of a spec waiting for approval are expected to fail. A pull request with a half-finished task therefore fails CI until its acceptance tests pass.
- 2026-12-30: Before approval, the block hook opens only the `[review-only]` paths of `protected-paths.txt`, not the paths a spec lists, because the agent writes that list. Acceptance tests therefore need their own folder.
- 2026-12-30: Spec documents carry no status or approval in their frontmatter: they are hashed, so it could never be updated.
- 2026-12-30: The `Unit:` line is a fixed rule in the `AGENTS.md` template, because the commit template ships only with an optional pack.
- 2026-12-21: The GitHub rule on `main` (changes through a pull request) stays. v4.0.0 work happens on branch `v4` until everything is done, then it is merged by PR and tagged `v4.0.0`. `AGENTS.md` git policy updated.
- 2026-12-21: Deny rules are `Edit(<glob>)` only. In Claude Code an `Edit` rule covers every tool that writes files, and `Write(<path>)` matches nothing (docs 2026-12-21). The guide's "as `Edit`/`Write` rules" should say so; tell RDD with the next exchange. Drift between the list, the deny rules and CODEOWNERS is exit 3, because every fix touches a protected file. Only the Claude Code deny rules are checked; the other harnesses get a note. The installer generates the rules, documented in the table, with no generator script.
- 2026-12-21: `check.sh` is a plain script (shellchecked, testable), not a template; `all` runs the project's `scripts/run-{lint,tests,build,acceptance}.sh` that exist. `done` tasks are not checked, so tasks finished before v4 need no record (the migration never backfills; narrowed 2026-12-30). `AGENTS.md`/`CLAUDE.md` changes are never "work", because `closing` updates them during task sessions.
- 2026-12-21: `approve` and `check` ship as bash only, with no `.ps1` twins; Windows uses Git Bash or WSL, which the hooks already need. One hashing implementation (`scripts/sdd-bar.sh`) can't drift. SDD stays Python-free (unlike RDD's `approve.py`). The GUIDE wording change is proposed to RDD.
- 2026-12-21: `check.sh all` stays off at local Stop by default; it always runs remotely, and the installer asks whether to turn it on locally.
- 2026-12-21: The bar's executable tests are the paths in `acceptance-tests.md` § Executable tests; scope entries are root-anchored globs in the same dialect as `protected-paths.txt`.
- 2026-12-20: Approval by word (GUIDE v6) joins v4.0.0. It is two-step because Claude Code's prompt hook also fires on scheduled tasks, `/loop`, subagent reports and cross-session messages, with no source field. It ships for Claude Code, Codex and Cursor; OpenCode and Antigravity use the command.
- 2026-12-20: The CI template is optional and not tied to one host. The installer asks whether to install CI and for which host (GitHub Actions, GitLab CI, others); the branch-protection checklist follows the chosen host.
- 2026-12-20: The kit repository keeps its own session memory in this file and in `CHANGELOG.md` `## Unreleased`; `todolist.md` and `bugs.md` stay local. The `closing` skill commits to `main` and pushes.
- 2026-12-20: The agreed guide is kept in `reference/best-practices-guide.md` as kit-internal source material, not installed into projects. The turn files of the exchange stay outside the repository.
