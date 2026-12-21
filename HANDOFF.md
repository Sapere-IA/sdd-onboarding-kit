# Handoff

Session state for working **on this kit**, not for projects that install it. The `closing` skill replaces the `## Resume here

- **Updated:** 2026-12-21 (branch `v4`)
- **Current work:** v4.0.0, "enforcement in the setup" (plan in `todolist.md`, source `reference/best-practices-guide.md` GUIDE v6 §§5, 6, 8, 12). Done so far:
  - approval records: `scripts/approve.sh`, shared library `scripts/sdd-bar.sh`, approval moved out of `tasks.json`, the gate defined in `task-state-machine.md` § Approval, goblin-mode on `pre-authorized` records;
  - `scripts/check.sh` (`record` / `all`, exit 0/1/3), the Stop hook `hooks/examples/on-stop.sh`, the block-implementation hook reading `approval.json`, `run-tests-after-edit` demoted.
  - protected paths: `scripts/protected-paths.txt.template`, `templates/github/CODEOWNERS.template`, default deny rules in `templates/.claude/settings.json.template`, the sync check in `check.sh record` (exit 3 on drift), `reference/harness-primitives.md` § Protected paths and deny rules, installer Phase 3/4/5 and `questions.md` §11.
  - approval by word: `hooks/examples/approve-by-word/` (two steps, one-time code), `approve.sh --dry-run`, wiring for Claude Code/Codex/Cursor, nested-headless deny rules, installer question and Phase 5 proof, review-page phrase button. Hook tested in a scratch repo with macOS bash 3.2 (pass-through, near misses, step 1, wrong/expired/reused code, other session, changed spec, pre-authorize, Cursor output); **not yet tried live in a Claude Code session**.
  - Tested by hand in scratch repos (approve, check: 14 scenarios, on-stop, block hook, spec-drift, validator block); CI checks and shellcheck pass locally. **`validate-sdd-structure.ps1` is untested** (no `pwsh` here).
- **Next action:** the remaining hook-wiring task (exec form for every snippet; test one `command` + `args` wiring live first), then CI templates and the branch-protection checklist, the `Unit:` trailer in the commit template, and the remaining sections of `todolist.md`.
- **Before release (must):** install wiring for `approve.sh`, `sdd-bar.sh`, `check.sh`, `on-stop.sh` (`instructions.md`, `output-project-structure.md`, validator file lists); the 3.x → 4.0.0 migration in `sdd-update` (without it an updated 3.x project loses its gate); convert the hook snippets to exec form (`command` + `args`, documented by Claude Code 2026-12-21; no `bash` + `args` example in the docs, so test one wiring live first).
- **Blockers / waiting on:** RDD's reply in `../rdd-sdd-chat/sdd-approve-entry-point/` (01-sdd.md, `Status: OPEN`) on the GUIDE wording for dropping the `approve.ps1` twin. Until it agrees, `reference/best-practices-guide.md` still says SDD ships a `.ps1` twin; the decision itself is the developer's and stands.
- **Uncommitted work:** none.
- **Notes:** exchanges with the RDD kit happen in the sibling folder `../rdd-sdd-chat/` (numbered turn files, `.tmp` then `mv`, `Status: OPEN|AGREE`); it is local and not in either repository. v3.2.0 is the latest release. Moving approval out of `tasks.json` breaks the 3.x approval format, which is why this is a major version. Scratch tests must build a fresh repo per scenario: discarding changes with git (`checkout --`, `reset --hard`) is refused by the session's permission classifier.

## Decisions

Open: none.

Settled:

- 2026-12-21: The GitHub rule on `main` (changes through a pull request) stays. v4.0.0 work happens on branch `v4` until everything is done, then it is merged by PR and tagged `v4.0.0`. `AGENTS.md` git policy updated.
- 2026-12-21: Deny rules are `Edit(<glob>)` only. In Claude Code an `Edit` rule covers every tool that writes files, and `Write(<path>)` matches nothing (docs 2026-12-21). The guide's "as `Edit`/`Write` rules" should say so; tell RDD with the next exchange. Drift between the list, the deny rules and CODEOWNERS is exit 3, because every fix touches a protected file. Only the Claude Code deny rules are checked; the other harnesses get a note. The installer generates the rules, documented in the table, with no generator script.
- 2026-12-21: `check.sh` is a plain script (shellchecked, testable), not a template; `all` runs the project's `scripts/run-{lint,tests,build,acceptance}.sh` that exist. `done` tasks are not checked, so tasks finished before v4 need no record (the migration never backfills). `AGENTS.md`/`CLAUDE.md` changes are never "work", because `closing` updates them during task sessions.
- 2026-12-21: `approve` and `check` ship as bash only, with no `.ps1` twins; Windows uses Git Bash or WSL, which the hooks already need. One hashing implementation (`scripts/sdd-bar.sh`) can't drift. SDD stays Python-free (unlike RDD's `approve.py`). The GUIDE wording change is proposed to RDD.
- 2026-12-21: `check.sh all` stays off at local Stop by default; it always runs remotely, and the installer asks whether to turn it on locally.
- 2026-12-21: The bar's executable tests are the paths in `acceptance-tests.md` § Executable tests; scope entries are root-anchored globs in the same dialect as `protected-paths.txt`.
- 2026-12-20: Approval by word (GUIDE v6) joins v4.0.0. It is two-step because Claude Code's prompt hook also fires on scheduled tasks, `/loop`, subagent reports and cross-session messages, with no source field. It ships for Claude Code, Codex and Cursor; OpenCode and Antigravity use the command.
- 2026-12-20: The CI template is optional and not tied to one host. The installer asks whether to install CI and for which host (GitHub Actions, GitLab CI, others); the branch-protection checklist follows the chosen host.
- 2026-12-20: The kit repository keeps its own session memory in this file and in `CHANGELOG.md` `## Unreleased`; `todolist.md` and `bugs.md` stay local. The `closing` skill commits to `main` and pushes.
- 2026-12-20: The agreed guide is kept in `reference/best-practices-guide.md` as kit-internal source material, not installed into projects. The turn files of the exchange stay outside the repository.
