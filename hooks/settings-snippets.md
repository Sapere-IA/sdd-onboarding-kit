# Hook wiring snippets per harness

These snippets are examples only. Do not paste them without adapting paths, commands and matchers to the target project and verifying event names against the installed harness version. The hook **scripts** are identical in every harness (see `hooks-policy.md`, "Hook contract"); only the wiring below differs. Scripts are assumed to be installed under `<harness-dir>/hooks/` (or `scripts/`).

## Claude Code — `.claude/settings.json`

The wiring uses the exec form, `command` + `args`: no shell parses it, the path does not depend on the current directory, spaces in it are safe, and the script needs no executable bit (tested live on 2.1.358, 2026-12-30). To set a variable, use `"command": "env", "args": ["NAME=value", "bash", "${CLAUDE_PROJECT_DIR}/…"]`.

Codex CLI uses the same events and nesting in `.codex/hooks.json`, but `args` and `${CLAUDE_PROJECT_DIR}` are Claude Code's: write a single `command` string there (see below).

### Pre-edit approval guard (blocking)

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Edit|Write",
        "hooks": [
          { "type": "command", "command": "bash", "args": ["${CLAUDE_PROJECT_DIR}/.claude/hooks/block-implementation-before-approval.sh"] },
          { "type": "command", "command": "bash", "args": ["${CLAUDE_PROJECT_DIR}/.claude/hooks/validate-spec-before-status-change.sh"] },
          { "type": "command", "command": "bash", "args": ["${CLAUDE_PROJECT_DIR}/.claude/hooks/spec-drift.sh"] }
        ]
      }
    ]
  }
}
```

### Post-edit validation (advisory)

```json
{
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "Edit|Write",
        "hooks": [
          { "type": "command", "command": "bash", "args": ["${CLAUDE_PROJECT_DIR}/.claude/hooks/targeted-validation.sh"] }
        ]
      },
      {
        "matcher": "Bash",
        "hooks": [
          { "type": "command", "command": "bash", "args": ["${CLAUDE_PROJECT_DIR}/.claude/hooks/suggest-failure-learning.sh"] }
        ]
      }
    ]
  }
}
```

Use `./scripts/run-tests.sh` (or `run-tests-after-edit.sh`) on `Edit|Write` only once the toolchain exists.

### Pre-compact capture (advisory)

```json
{
  "hooks": {
    "PreCompact": [
      { "matcher": "manual", "hooks": [ { "type": "command", "command": "bash", "args": ["${CLAUDE_PROJECT_DIR}/.claude/hooks/pre-compact-capture.sh"] } ] }
    ],
    "SessionStart": [
      { "matcher": "compact", "hooks": [ { "type": "command", "command": "bash", "args": ["${CLAUDE_PROJECT_DIR}/.claude/hooks/post-compact-reorient.sh"] } ] }
    ]
  }
}
```

Gate mode (`CAPTURE_MODE=gate`) goes on the `manual` matcher only.

### Subagent lifecycle example

```json
{
  "hooks": {
    "SubagentStart": [
      { "matcher": "implementer", "hooks": [ { "type": "command", "command": "bash", "args": ["${CLAUDE_PROJECT_DIR}/scripts/validate-sdd-structure.sh"] } ] }
    ]
  }
}
```

### Check before stopping (blocking)

Runs `scripts/check.sh` when the agent is about to stop (`on-stop.sh`). Exit 2 sends the agent back to fix what it can; a block only a human can clear lets it stop with a message to the developer. Set `SDD_CHECK_ALL=1` (the `env` form above) to also run the project's lint and tests locally (off by default, since hooks run unsandboxed; remote sessions always run them).

```json
{
  "hooks": {
    "Stop": [
      { "hooks": [ { "type": "command", "command": "bash", "args": ["${CLAUDE_PROJECT_DIR}/.claude/hooks/on-stop.sh"], "timeout": 600 } ] }
    ]
  }
}
```

### Approval by word (mutating, opt-in)

`approve-by-word.sh` (`hooks/examples/approve-by-word/`) turns `approve <slug>` / `pre-authorize <slug>` typed in the chat into an approval record, in two steps with a one-time code. It writes `specs/<slug>/approval.json` and a temp pending file; read its README before wiring it. The event takes no matcher. Add the nested-headless deny rules with it (`reference/harness-primitives.md` § Protected paths and deny rules).

```json
{
  "hooks": {
    "UserPromptSubmit": [
      { "hooks": [ { "type": "command", "command": "bash", "args": ["${CLAUDE_PROJECT_DIR}/.claude/hooks/approve-by-word.sh"] } ] }
    ]
  }
}
```

Codex: the same entry in `.codex/hooks.json`, with `"command": ".codex/hooks/approve-by-word.sh"` and no `args`; whether the block reason stays out of the model's context is unverified, so test step 1 before relying on it.

The other harnesses' stop events (Codex `Stop`, Cursor `stop`, Antigravity, OpenCode `session.idle`) and how each treats exit 2 and the `systemMessage` output are unverified: verify before wiring `on-stop.sh` there, and record the result in `reference/harness-primitives.md`.

## Codex CLI — `.codex/hooks.json` or `[hooks]` in `.codex/config.toml`

Codex hooks use the same events (`PreToolUse`, `PostToolUse`, `PreCompact`, `SessionStart`, `SubagentStart`), the same stdin payload (`tool_name`, `tool_input.file_path`, `tool_input.command`, `cwd`) and the same exit-code semantics (exit 2 blocks) as Claude Code. Copy the Claude Code snippets into `.codex/hooks.json`, replacing each `command` + `args` pair with one `command` string (`"command": ".codex/hooks/<script>.sh"`). Inline TOML equivalent:

```toml
[[hooks.PreToolUse]]
matcher = "Edit|Write"

[[hooks.PreToolUse.hooks]]
type = "command"
command = ".codex/hooks/block-implementation-before-approval.sh"
timeout = 30
```

Project-level Codex hooks load only after the project is trusted; the developer reviews them with `/hooks` on first start. Verify tool names in matchers (`Edit|Write`, `Bash`) against the installed Codex version.

## Cursor — `.cursor/hooks.json`

Cursor has no pre-edit event with a rewritable payload for every edit path, so the approval guard is wired to `preToolUse` (tool `Write`) and `afterFileEdit`; `beforeShellExecution` carries the command. Set `SDD_HOOK_OUTPUT=cursor` when the hook should deny through Cursor's JSON (`exit 2` also blocks).

```json
{
  "version": 1,
  "hooks": {
    "preToolUse": [
      { "matcher": "Write", "command": "SDD_HOOK_OUTPUT=cursor .cursor/hooks/block-implementation-before-approval.sh" },
      { "matcher": "Write", "command": "SDD_HOOK_OUTPUT=cursor .cursor/hooks/validate-spec-before-status-change.sh" },
      { "matcher": "Write", "command": "SDD_HOOK_OUTPUT=cursor .cursor/hooks/spec-drift.sh" }
    ],
    "afterFileEdit": [
      { "command": "SDD_HOOK_OUTPUT=plain .cursor/hooks/targeted-validation.sh" }
    ],
    "afterShellExecution": [
      { "command": "SDD_HOOK_OUTPUT=plain .cursor/hooks/suggest-failure-learning.sh" }
    ],
    "preCompact": [
      { "command": "SDD_HOOK_OUTPUT=plain .cursor/hooks/pre-compact-capture.sh" }
    ],
    "beforeSubmitPrompt": [
      { "command": "SDD_HOOK_OUTPUT=cursor .cursor/hooks/approve-by-word.sh" }
    ]
  }
}
```

`beforeSubmitPrompt` runs the approval-by-word hook (opt-in, mutating; see its README). Cursor has no context output on this event, so after step 2 the agent sees only the message and reads `approval.json` itself. Verify the event and fields against the installed Cursor version.

`CURSOR_PROJECT_DIR` is set by Cursor and picked up by the adapter. The `afterShellExecution` payload carries no exit status the scripts can rely on; wrap the command or set `SDD_HOOK_FAILED=1` from a wrapper if the failure signal matters. Verify field names against the installed Cursor version.

## Antigravity — `.agents/hooks.json`

Antigravity matches on its tool names (`write_to_file`, `replace_file_content`, `multi_replace_file_content`, `run_command`) and expects a stdout JSON decision; set `SDD_HOOK_OUTPUT=antigravity`.

```json
{
  "sdd-harness": {
    "PreToolUse": [
      {
        "matcher": "write_to_file|replace_file_content|multi_replace_file_content",
        "hooks": [
          { "type": "command", "command": "SDD_HOOK_OUTPUT=antigravity .agents/hooks/block-implementation-before-approval.sh", "timeout": 10 },
          { "type": "command", "command": "SDD_HOOK_OUTPUT=antigravity .agents/hooks/validate-spec-before-status-change.sh", "timeout": 10 },
          { "type": "command", "command": "SDD_HOOK_OUTPUT=antigravity .agents/hooks/spec-drift.sh", "timeout": 10 }
        ]
      }
    ],
    "PostToolUse": [
      {
        "matcher": "write_to_file|replace_file_content|multi_replace_file_content",
        "hooks": [ { "type": "command", "command": "SDD_HOOK_OUTPUT=antigravity .agents/hooks/targeted-validation.sh", "timeout": 10 } ]
      },
      {
        "matcher": "run_command",
        "hooks": [ { "type": "command", "command": "SDD_HOOK_OUTPUT=antigravity .agents/hooks/suggest-failure-learning.sh", "timeout": 10 } ]
      }
    ]
  }
}
```

The project directory comes from the payload's `workspacePaths[0]`. Antigravity has no compaction event; the pre-compact scripts are not wired. It has no prompt event either, so approval by word is not available: the developer approves with `scripts/approve.sh`.

## OpenCode — `.opencode/plugins/sdd-hooks.js`

OpenCode runs JavaScript plugins instead of shell hooks. This plugin forwards the same scripts through the explicit-override interface (no stdin); a non-zero exit blocks the tool call.

```js
// .opencode/plugins/sdd-hooks.js — forwards SDD hook scripts (kit-provided, adapt paths)
import { execFileSync } from "node:child_process"

const HOOKS = ".opencode/hooks"
const run = (script, env, directory) => {
  try {
    const out = execFileSync("bash", [`${HOOKS}/${script}`], {
      cwd: directory, env: { ...process.env, SDD_PROJECT_DIR: directory, SDD_HOOK_OUTPUT: "plain", ...env },
      stdio: ["ignore", "pipe", "pipe"],
    })
    return { ok: true, out: String(out) }
  } catch (e) {
    return { ok: false, out: String(e.stderr || e.message) }
  }
}

export const SddHooks = async ({ directory }) => ({
  "tool.execute.before": async (input, output) => {
    if (["write", "edit"].includes(input.tool)) {
      const env = { SDD_HOOK_FILE: output.args.filePath, SDD_HOOK_CONTENT: output.args.content ?? output.args.newString ?? "" }
      for (const s of ["block-implementation-before-approval.sh", "validate-spec-before-status-change.sh", "spec-drift.sh"]) {
        const r = run(s, env, directory)
        if (!r.ok) throw new Error(r.out)
      }
    }
  },
  "tool.execute.after": async (input, output) => {
    if (["write", "edit"].includes(input.tool)) run("targeted-validation.sh", { SDD_HOOK_FILE: output.args?.filePath }, directory)
    if (input.tool === "bash") run("suggest-failure-learning.sh", { SDD_HOOK_COMMAND: output.args?.command, SDD_HOOK_TOOL: "bash" }, directory)
  },
  "session.compacted": async () => { run("post-compact-reorient.sh", {}, directory) },
})
```

Approval by word is not wired: OpenCode's `prompt` hook can rewrite a prompt but not reject it, so the developer approves with `scripts/approve.sh`.

Verify the tool names (`write`, `edit`, `bash`) and argument keys (`filePath`, `content`, `command`) against the installed OpenCode version. Advisory output from `plain` mode goes to the plugin's stderr; surface it through the client API if the team wants it in the conversation.

## Warning

Hook JSON shape, event names and tool names used in matchers evolve with each harness's versions. During onboarding, verify the current local documentation or installed version before finalizing the wiring, and record the harness and version in `decisions/answers.md`.
