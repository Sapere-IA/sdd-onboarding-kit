# Handoff

Session state for working **on this kit**, not for projects that install it. The `closing` skill replaces the `## Resume here

- **Updated:** 2026-12-21
- **Current work:** v4.0.0, "enforcement in the setup" (plan in `todolist.md`, source `reference/best-practices-guide.md` GUIDE v6 §5.2 and §12). Started the approval-record tasks:
  - `scripts/approve.sh` writes `specs/<slug>/approval.json`; `scripts/sdd-bar.sh` is the shared library for bar files, hashing and scope. Both are tested by hand in a scratch repo (record written; CRLF and trailing-whitespace changes don't change the hash; refusals for `claim`, `--scope` on a human approval, an unreadable design row, an unknown unit, a bad glob, a missing test path) and pass shellcheck. Not wired into `instructions.md`, the validators or `output-project-structure.md` yet.
  - The design and acceptance-test templates and `spec-format.md` define the parseable scope and the § Executable tests section.
- **Next action:** the rest of the approval-record section: retire the `tasks.json` approval fields and `scope` array, and the feedback flow (on `verdict: approve` print the phrase and the command, apply nothing). Then the check script, which sources `sdd-bar.sh`.
- **Blockers / waiting on:** RDD's reply in `../rdd-sdd-chat/sdd-approve-entry-point/` (01-sdd.md, `Status: OPEN`) on the GUIDE wording for dropping the `approve.ps1` twin. Until it agrees, `reference/best-practices-guide.md` still says SDD ships a `.ps1` twin; the decision itself is the developer's and stands.
- **Uncommitted work:** none.
- **Notes:** exchanges with the RDD kit happen in the sibling folder `../rdd-sdd-chat/` (numbered turn files, `.tmp` then `mv`, `Status: OPEN|AGREE`); it is local and not in either repository. v3.2.0 is the latest release. Moving approval out of `tasks.json` breaks the 3.x approval format, which is why this is a major version.

## Decisions

Open:

- None.

Settled:

- 2026-12-21: `approve` and `check` ship as bash only, with no `.ps1` twins; Windows uses Git Bash or WSL, which the hooks already need. One hashing implementation (`scripts/sdd-bar.sh`) can't drift. SDD stays Python-free (unlike RDD's `approve.py`). The GUIDE wording change is proposed to RDD.
- 2026-12-21: `check.sh all` stays off at local Stop by default; it always runs remotely, and the installer asks whether to turn it on locally.
- 2026-12-21: The bar's executable tests are the paths in `acceptance-tests.md` § Executable tests; scope entries are root-anchored globs in the same dialect as `protected-paths.txt`.
- 2026-12-20: Approval by word (GUIDE v6) joins v4.0.0. It is two-step because Claude Code's prompt hook also fires on scheduled tasks, `/loop`, subagent reports and cross-session messages, with no source field. It ships for Claude Code, Codex and Cursor; OpenCode and Antigravity use the command.
- 2026-12-20: The CI template is optional and not tied to one host. The installer asks whether to install CI and for which host (GitHub Actions, GitLab CI, others); the branch-protection checklist follows the chosen host.
- 2026-12-20: The kit repository keeps its own session memory in this file and in `CHANGELOG.md` `## Unreleased`; `todolist.md` and `bugs.md` stay local. The `closing` skill commits to `main` and pushes.
- 2026-12-20: The agreed guide is kept in `reference/best-practices-guide.md` as kit-internal source material, not installed into projects. The turn files of the exchange stay outside the repository.
