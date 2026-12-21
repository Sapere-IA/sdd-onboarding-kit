# Instructions for coding agents working inside this kit

This repository is an SDD onboarding kit. It is not the target project configuration. These instructions apply to any coding agent (Claude Code, Codex, Cursor, OpenCode, Antigravity or another harness) opened in this repository.

When the developer asks to install or configure SDD in another repository:

1. Start by reading `instructions.md`.
2. Then read `questions.md`.
3. Then read `output-project-structure.md`.
4. Use the files under `templates/`, `agents/`, `skills/`, `hooks/`, `mcps/`, and `scripts/` as source material.
5. Do not treat this kit's root `AGENTS.md`/`CLAUDE.md` as the final project instruction file.
6. Generate or update the target project's own `AGENTS.md` from `templates/AGENTS.md.template` (plus the `CLAUDE.md` import stub from `templates/CLAUDE.md.template` when Claude Code is one of the harnesses).
7. Map the kit's reference layout (`.claude/`) to the harness being installed using `reference/harness-primitives.md`.
8. Ask the developer before enabling hooks, configuring MCPs, changing git policy, or assuming test/lint commands.

The final goal is to create a project-specific SDD harness, not to explain SDD abstractly.

When the developer asks to make changes in this repository:

1. If `todolist.md` exists (it is gitignored and local-only), read it: it contains the tasks to be done. If it does not exist, ask the developer what to change.
2. Complete the tasks. You may need to modify some of the hooks, MCPs, templates, etc.
3. If `bugs.md` exists (also gitignored and local-only), check that the bugs it describes are solved.
4. Mark with X all the checkboxes of the tasks/bugs you complete.
5. After adding, renaming or deleting kit files, run `scripts/update-manifest.sh` to regenerate `manifest.md`.
6. Keep every installable file harness-neutral: no harness name or harness-specific command in agents, skills, templates or policies unless it is inside a per-harness table or example.
7. Start a session by reading `HANDOFF.md`, and end it with the `closing` skill (see below), so the next session can resume from the files instead of the chat.

## Session memory and `closing` in this repository

The `closing` skill (`skills/closing/SKILL.md`) is written for installed projects. In this repository it runs against the kit's own files instead. Claude Code picks it up through a local link that is gitignored: `mkdir -p .claude/skills && ln -s ../../skills/closing .claude/skills/closing`. Other harnesses, and cloud sessions without the link, follow the same file by hand.

| `closing` expects | In this kit |
|---|---|
| `tasks.json`, spec subtask markers | `todolist.md` checkboxes (local) |
| known problems | `bugs.md` (local) |
| `## Resume here` in `history.md` | `HANDOFF.md`, replaced on each close. It is committed so that cloud sessions and other machines can resume. The kit is public, so leave out personal paths and private notes. |
| decision logs | the `## Decisions` list in `HANDOFF.md` while the work is open; the settled decisions go into the `CHANGELOG.md` entry at release |
| `history.md` entries for finished work | the `## Unreleased` section of `CHANGELOG.md`, extended on each close. At release, rename it to `## X.Y.Z — date`, write its Migration steps, bump `VERSION`, and add the `sdd-update` steps for the new version. |
| project memory | the harness's own project memory, per `reference/memory-policy.md` |

`specs/`, `decisions/`, `templates/` and the root `history`/`tasks` names are material the kit installs into other projects. Never write this repository's session state there, because it would ship to every install.

Git policy for this repository: `main` changes only through a pull request (GitHub enforces it). Work on a branch, commit and push the branch; a major version lives on one branch (`v4` for 4.0.0) until it is complete, then it is merged by PR and tagged (`v4.0.0`). Never merge without the developer. Commit messages follow the existing style (`feat: vX.Y.Z — …` for releases; `fix:`, `docs:` and `chore:` for the rest). Never force-push. Run `scripts/update-manifest.sh` before committing whenever files were added, renamed or deleted, because CI fails on a stale `manifest.md`.
