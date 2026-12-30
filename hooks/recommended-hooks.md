# Recommended SDD hooks

This file describes hooks that can be enabled after developer approval. Event names below are the Claude Code / Codex names; the equivalents for Cursor, Antigravity and OpenCode, and the wiring for each harness, are in `settings-snippets.md`. The scripts themselves are the same in every harness (`hooks-policy.md`, "Hook contract").

## 1. Block implementation before approval

Purpose: prevent edits to source files until an active task (`human_approved` / `in_progress`) has an approval record in `specs/<slug>/approval.json`.

Recommended event:

- `PreToolUse`

Recommended matchers:

- `Edit`
- `Write`

Script:

```text
hooks/examples/block-implementation-before-approval.sh
```

## 2. Check before stopping

Purpose: run `scripts/check.sh` before the agent stops. `record` always (approval records, spec hashes, scope, traceability, placeholders; no project code); `all` (plus the project's lint, tests and build) in remote sessions, or locally when the developer opts in with `SDD_CHECK_ALL=1`. Agent-fixable failures send it back (exit 2, at most 3 times per session); a block only a human can clear lets it stop with a message.

Recommended event:

- `Stop` (timeout 600 s)

Script:

```text
hooks/examples/on-stop.sh
```

Optional advisory alternative, not recommended by default: `hooks/examples/run-tests-after-edit.sh` (`PostToolUse`, `Edit|Write`) runs the test command after every edit. The Stop hook replaces it: one run per stop instead of one per edit, and CI runs the same checks.

## 3. Validate specs before status changes

Purpose: ensure `requirements.md`, `design.md` and `tasks.md` exist before a task can move to `spec_ready`.

The script reads the hook payload from stdin (or `SDD_HOOK_FILE` / `SDD_HOOK_CONTENT`), acts only when the tool call edits `tasks.json` and the proposed content contains `spec_ready`, then verifies the three core spec files exist for the affected feature slug(s). State is read from `tasks.json` and the tool input via `jq`, not from spec file content. It fails open (warning, exit 0) when `jq` is unavailable.

Recommended event:

- `PreToolUse`

Recommended matchers:

- `Edit|Write`

Script:

```text
hooks/examples/validate-spec-before-status-change.sh
```

## 4. Block destructive commands

Purpose: prevent accidental destructive shell commands.

Recommended event:

- `PreToolUse`

Recommended matcher:

- `Bash`

Examples of commands to block or confirm:

- `rm -rf`
- `git reset --hard`
- `git clean -fd`
- `drop database`
- direct edits to secrets or production configs.

## 5. Notify for human approval

Purpose: alert the developer when the agent stops at `spec_ready`.

Recommended event:

- `Stop`
- `Notification`

This is environment-specific and should be configured per OS/team.

## 6. Suggest failure learning (advisory only)

Purpose: when the same validation command fails more than once in a session, remind the agent that the `failure-learning` skill exists. The hook never writes memory and never blocks — any memory write goes through the skill's mandatory confirmation prompt.

Recommended event:

- `PostToolUse`

Recommended matcher:

- `Bash`

Script and details:

```text
hooks/examples/failure-learning/suggest-failure-learning.sh
hooks/examples/failure-learning/README.md
```

Only useful if the `failure-learning` skill pack is installed. Adapt the script's `watch_pattern` to the project's real test/lint commands before enabling.

## 7. Pre-compact capture (advisory)

Purpose: before the context window is compacted, remind that unresolved decisions, current task state, failures, and architecture constraints must live in durable artifacts (`tasks.json`, `specs/`, `decisions/`, `history.md`), not in chat history. A companion script reorients the agent after compaction. Neither script writes memory or project files.

Recommended events:

- `PreCompact` (matcher `manual`; add `auto` for warn mode only)
- `SessionStart` (matcher `compact`) for the reorientation companion

Only harnesses with a compaction event (Claude Code, Codex, Cursor, OpenCode via `session.compacted`) can wire these.

Scripts and details:

```text
hooks/examples/pre-compact-capture/pre-compact-capture.sh
hooks/examples/pre-compact-capture/post-compact-reorient.sh
hooks/examples/pre-compact-capture/README.md
```

Optional `gate` mode blocks the first manual compaction per session with the persistence checklist as the reason. Never wire gate mode to the `auto` matcher.

## 8. Targeted validation (advisory)

Purpose: after an edit, suggest — or optionally run — the targeted check matching the changed file instead of the full suite: frontend changes → frontend checks, backend changes → backend tests, schema changes → migration checks. Never blocks.

Recommended event:

- `PostToolUse`

Recommended matcher:

- `Edit|Write`

Script and details:

```text
hooks/examples/targeted-validation/targeted-validation.sh
hooks/examples/targeted-validation/README.md
```

Adapt the `RULES` table (path pattern → command) to the project's confirmed commands before enabling. Default mode suggests; `VALIDATION_MODE=run` executes the mapped command synchronously.

## 9. Spec drift (advisory by default, blocking opt-in)

Purpose: detect edits outside the approved task scope — files the design/spec did not anticipate. Reads the scope of the latest approval record in `specs/<slug>/approval.json` of each active task (copied from `design.md` by `scripts/approve.sh`). No record means nothing to enforce. A fast local warning; `check.sh record` is the real scope check.

Recommended event:

- `PreToolUse`

Recommended matcher:

- `Edit|Write`

Script and details:

```text
hooks/examples/spec-drift/spec-drift.sh
hooks/examples/spec-drift/README.md
```

`DRIFT_MODE=warn` (default) warns; `DRIFT_MODE=block` denies the edit until the file is in `design.md` and the changed spec is approved again. Start in warn mode.

## 10. Approval by word (mutating, opt-in)

Purpose: let the developer approve a spec from the chat. `approve <slug>` (or `pre-authorize <slug>`) as the whole message is blocked and shows only the developer a summary, the scope, short hashes and a one-time code. `approve <slug> <code>` then runs `scripts/approve.sh --via prompt`, which writes the same record as the command. The code keeps scheduled tasks, loops, subagent reports and other sessions from approving: those prompts fire the same event.

It is the only kit hook that writes project files (`specs/<slug>/approval.json`, plus a pending file in the temp directory). Enable it only when the developer says yes, together with the nested-headless deny rules (`reference/harness-primitives.md` § Protected paths and deny rules). Without it, the developer approves with the command.

Recommended event:

- `UserPromptSubmit` (Claude Code, Codex); `beforeSubmitPrompt` (Cursor). OpenCode and Antigravity have no usable prompt event.

Script and details:

```text
hooks/examples/approve-by-word/approve-by-word.sh
hooks/examples/approve-by-word/README.md
```
