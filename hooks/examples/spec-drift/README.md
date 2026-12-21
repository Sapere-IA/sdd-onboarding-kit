# Spec-drift hook example (advisory by default, blocking opt-in)

Detects edits outside the approved task's scope — files the design/spec
did not anticipate. Example only — **disabled by default**, like every
kit hook.

## Where the scope comes from

The hook reads the `scope` of the latest approval record in
`specs/<slug>/approval.json` of each active task (`human_approved` or
`in_progress` in `tasks.json`):

```json
[{ "kind": "human", "unit": "auth-session", "gate": ["start"],
   "scope": ["/src/auth/*", "/src/middleware/session.*", "/tests/auth/**"] }]
```

`scripts/approve.sh` copies the scope from `design.md` § Files to change
and § Documentation targets when the developer approves, so nobody types it
separately. No record means nothing to enforce: the hook stays silent. It is
a fast local warning; `check.sh record` is the real scope check. Spec and
harness files (`specs/`, `tasks.json`, `history.md`, `decisions/`,
`AGENTS.md`, and the harness directories `.claude/`, `.codex/`, `.cursor/`,
`.opencode/`, `.agents/`) are always in scope.

## Strictness

| Mode | Behavior | Class |
|---|---|---|
| `DRIFT_MODE=warn` (default) | Allows the edit; injects a warning that it drifted from the approved scope. | Advisory |
| `DRIFT_MODE=block` | Denies the edit with the reason; the fix is to add the file to `design.md` and get a new approval. | Blocking |

Start in `warn` mode; move to `block` only after the team trusts the
scope data (`hooks/hooks-policy.md` rollout rule). The hook supports the
SDD state machine — out-of-scope work returns to the spec, it is not
silently absorbed.

## Guarantee

- Writes nothing, anywhere. Warn mode never interferes.
- Fails open (allows, silent) without `jq`, without `tasks.json`,
  without active approved tasks, or without approval records.
- Known limitation: with several active tasks the union of their scopes
  is allowed — the hook does not know which task an edit belongs to.

## Installation (after explicit developer approval)

Copy the script into the target project's hook directory (`<harness-dir>/hooks/`, e.g. `.claude/hooks/`), make it executable, and wire it in the harness's hook file using the matching snippet in `hooks/settings-snippets.md` (Claude Code `.claude/settings.json`, Codex `.codex/hooks.json`, Cursor `.cursor/hooks.json`, Antigravity `.agents/hooks.json`, OpenCode plugin). The script is harness-neutral (`hooks/hooks-policy.md`, "Hook contract"); set `SDD_HOOK_OUTPUT` in the wiring where the snippet says so. Claude Code example:

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Edit|Write",
        "hooks": [
          {
            "type": "command",
            "command": ".claude/hooks/spec-drift.sh"
          }
        ]
      }
    ]
  }
}
```

For block mode, set `DRIFT_MODE=block` in the environment or change the
default at the top of the script.

## Version note

The deny output format and the payload field names can evolve between
harness versions (the adapter block selects them via `SDD_HOOK_OUTPUT`). Verify against the installed
version's hook documentation before enabling — the kit-wide rule in
`hooks/settings-snippets.md` applies.

## Environment

Bash plus `jq` (Git Bash or WSL on Windows). Without `jq` the hook warns
and allows — it never blocks.
