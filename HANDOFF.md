# Handoff

Session state for working **on this kit**, not for projects that install it. The `closing` skill replaces the `## Resume here` block on each close (see "Session memory and `closing`" in `AGENTS.md`).

## Resume here

- **Updated:** 2026-12-20
- **Current work:** planning v4.0.0, "enforcement in the setup". Its source is a best-practices guide agreed with the research (RDD) kit after reviewing the article "Rethinking Claude Code best practices". v4.0.0 adds:
  - **Approval records:** an `approval.json` that only a human-run `approve` script writes, holding hashes of the spec.
  - **Protected paths:** a `protected-paths.txt` from which the deny rules and CODEOWNERS are generated.
  - **A `check.sh` script:** modes `record` and `all`; exit codes 0 (pass), 1 (agent can fix), 3 (blocked on a human).
  - **A Stop hook** that runs `check.sh` before the agent stops.
  - **Approval by word:** an optional prompt-submit hook, so a person approves by typing `approve <slug>` in the chat and confirming with a one-time code (Claude Code, Codex, Cursor).
  - **An optional CI template:** CI is the only enforced layer that reaches every session; the installer asks whether to install it and for which host.
  - **Read-only leader and reviewer roles.**
  - **A slimmer `AGENTS.md` template.**
  - **A 3.x → 4.0.0 migration** that never creates approval records on its own.
- **Source:** `reference/best-practices-guide.md`, now GUIDE **v6**: v5 plus **approval by word**, agreed with RDD in the follow-up exchange `approval-by-word/` (turns 01–05, 2026-12-20). A non-technical human approves by typing `approve <slug>` in the chat; a prompt-submit hook blocks it, shows only the human a summary and a one-time code, and the human confirms with `approve <slug> <code>`. §12 is the SDD part; §5.2 has the by-word design.
- **Task list:** the v4.0.0 section of `todolist.md`: 49 tasks (8 added for approval by word). It is a local, gitignored file, so a clone or cloud session will not have it; work from guide §5.2 and §12 instead.
- **Next action:** settle the two open decisions below, then start the approval-record tasks.
- **Blockers / waiting on:** the developer's decisions below.
- **Uncommitted work:** none.
- **Notes:** exchanges with the RDD kit happen in the sibling folder `../rdd-sdd-chat/` (numbered turn files, `.tmp` then `mv`, `Status: OPEN|AGREE`); it is local and not in either repository. v3.2.0 is the latest release. Moving approval out of `tasks.json` breaks the 3.x approval format, which is why this is a major version.

## Decisions

Open:

1. Do the `approve` and `check` scripts ship Windows `.ps1` versions from day one? Recommendation: `approve.ps1` yes, `check` bash only. Approval by word runs the bash script through the hook, so `approve.ps1` now serves only technical Windows users who run the command.
2. Should `check.sh all` stay off at local Stop by default? Recommendation: yes, always on remotely, local opt-in asked at install.

Settled:

- 2026-12-20: Approval by word (GUIDE v6) joins v4.0.0. It is two-step because Claude Code's prompt hook also fires on scheduled tasks, `/loop`, subagent reports and cross-session messages, with no source field. It ships for Claude Code, Codex and Cursor; OpenCode and Antigravity use the command.
- 2026-12-20: The CI template is optional and not tied to one host. The installer asks whether to install CI and for which host (GitHub Actions, GitLab CI, others); the branch-protection checklist follows the chosen host.
- 2026-12-20: The kit repository keeps its own session memory in this file and in `CHANGELOG.md` `## Unreleased`; `todolist.md` and `bugs.md` stay local. The `closing` skill commits to `main` and pushes.
- 2026-12-20: The agreed guide is kept in `reference/best-practices-guide.md` as kit-internal source material, not installed into projects. The turn files of the exchange stay outside the repository.
