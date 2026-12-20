# Handoff

Session state for working **on this kit**, not for projects that install it. The `closing` skill replaces the `## Resume here` block on each close (see "Session memory and `closing`" in `AGENTS.md`).

## Resume here

- **Updated:** 2026-12-20
- **Current work:** planning v4.0.0, "enforcement in the setup". Its source is a best-practices guide agreed with the research (RDD) kit after reviewing the article "Rethinking Claude Code best practices". v4.0.0 adds:
  - **Approval records:** an `approval.json` that only a human-run `approve` script writes, holding hashes of the spec.
  - **Protected paths:** a `protected-paths.txt` from which the deny rules and CODEOWNERS are generated.
  - **A `check.sh` script:** modes `record` and `all`; exit codes 0 (pass), 1 (agent can fix), 3 (blocked on a human).
  - **A Stop hook** that runs `check.sh` before the agent stops.
  - **A CI template:** CI is the only enforced layer that reaches every session.
  - **Read-only leader and reviewer roles.**
  - **A slimmer `AGENTS.md` template.**
  - **A 3.x → 4.0.0 migration** that never creates approval records on its own.
- **Source:** `reference/best-practices-guide.md` (the agreed guide; §12 is the SDD part).
- **Task list:** the v4.0.0 section of `todolist.md`: 41 tasks. It is a local, gitignored file, so a clone or cloud session will not have it; work from guide §12 instead.
- **Next action:** answer the three open decisions below, then start the approval-record tasks.
- **Blockers / waiting on:** the developer's decisions below.
- **Uncommitted work:** none.
- **Notes:** v3.2.0 is the latest release. Moving approval out of `tasks.json` breaks the 3.x approval format, which is why this is a major version.

## Decisions

Open:

1. Should the CI template target GitHub Actions only?
2. Do the `approve` and `check` scripts ship Windows `.ps1` versions from day one?
3. Should `check.sh all` stay off at local Stop by default?

Settled:

- 2026-12-20: The kit repository keeps its own session memory in this file and in `CHANGELOG.md` `## Unreleased`; `todolist.md` and `bugs.md` stay local. The `closing` skill commits to `main` and pushes.
- 2026-12-20: The agreed guide is kept in `reference/best-practices-guide.md` as kit-internal source material, not installed into projects. The turn files of the exchange stay outside the repository.
