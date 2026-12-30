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

Codex: the same entry in `.codex/hooks.json`, in the Codex command form (below). Its docs don't say whether the block reason stays out of the model's context, so test step 1 before relying on it.

`on-stop.sh` in the other harnesses (docs 2026-12-30): Codex `Stop` treats exit 2 like Claude Code, so the same entry works. Cursor's app continues only on a `followup_message`, which the script prints with `SDD_HOOK_OUTPUT=cursor`; its terminal ignores the output of `Stop`, so there CI is the only check. OpenCode has no blocking stop event. Antigravity: unverified.

## Codex CLI — `.codex/hooks.json` or `[hooks]` in `.codex/config.toml`

Codex uses the same events (`PreToolUse`, `PostToolUse`, `PreCompact`, `SessionStart`, `SubagentStart`, `Stop`, `UserPromptSubmit`), nesting and exit codes (exit 2 blocks) as Claude Code. Copy the Claude Code snippets into `.codex/hooks.json` and replace each `command` + `args` pair with one `command` string that starts from the repository root, because Codex runs hooks in the folder the session started in:

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Edit|Write",
        "hooks": [
          { "type": "command", "command": "r=$(git rev-parse --show-toplevel) && SDD_PROJECT_DIR=\"$r\" bash \"$r/.codex/hooks/block-implementation-before-approval.sh\"", "timeout": 30 }
        ]
      }
    ]
  }
}
```

- **File edits** go through `apply_patch`. The matchers `Edit` and `Write` match it, but the payload has the patch text in `tool_input.command` and no `file_path`; one patch can change several files. The adapter reads the paths from the patch.
- **Trust:** project hooks load only in a trusted project, and Codex skips each new or changed hook until the developer trusts it in `/hooks`. After every kit update that changes the wiring, they do it again. `codex exec` skips untrusted hooks too.
- **PreCompact:** the documented way to stop a compaction is `{"continue": false}`, not exit 2, so use the capture hook in `warn` mode.
- Use `hooks.json` or `[hooks]` in `config.toml`, not both: Codex loads both and warns.

## Cursor — `.cursor/hooks.json`

Cursor's docs now live at `docs.grok.com/build` under the name Grok Build, with two surfaces that read hooks differently (docs 2026-12-30):

| | App (Agents Window) | Terminal (`grok`) |
| --- | --- | --- |
| Reads | `.cursor/hooks.json`, and `.claude/settings.json` (setting on by default) | `.grok/hooks/*.json`, `.cursor/hooks.json` and `.claude/settings.json` |
| Trust | the workspace | `/hooks-trust`, or `--trust` at launch |
| Payload | snake_case, as below | camelCase: `toolName`, `toolInput`, `workspaceRoot`, `sessionId` |
| Deny | `{"permission":"deny"}` or exit 2 | `{"decision":"deny"}` or exit 2 |
| A hook that crashes or times out | allows, unless `failClosed: true` | same; the default `PreToolUse` timeout is 5 seconds |

`SDD_HOOK_OUTPUT=cursor` prints both deny shapes and exits 2, so one `.cursor/hooks.json` serves both. The field names inside the terminal's `toolInput` are not documented: test the guard there before relying on it. When the project also has the Claude Code wiring, both surfaces run it as well, so each hook runs twice; install the wiring for one of the two.

The approval guard is wired to `preToolUse` (tool `Write`) with `failClosed`; `beforeShellExecution` carries the command.

```json
{
  "version": 1,
  "hooks": {
    "preToolUse": [
      { "matcher": "Write", "command": "SDD_HOOK_OUTPUT=cursor .cursor/hooks/block-implementation-before-approval.sh", "timeout": 30, "failClosed": true },
      { "matcher": "Write", "command": "SDD_HOOK_OUTPUT=cursor .cursor/hooks/validate-spec-before-status-change.sh", "timeout": 30, "failClosed": true },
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
    ],
    "stop": [
      { "command": "SDD_HOOK_OUTPUT=cursor .cursor/hooks/on-stop.sh", "timeout": 600 }
    ]
  }
}
```

`beforeSubmitPrompt` runs the approval-by-word hook (opt-in, mutating; see its README). Cursor has no context output on this event, so after step 2 the agent sees only the message and reads `approval.json` itself. In the terminal, the block reason is shown to the developer and not added to the model's context; the app's docs don't say, so test step 1 there. `preCompact` can't block in either.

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

OpenCode runs JavaScript plugins instead of shell hooks. V1 plugins don't run in V2, and V2 changed the tool arguments (`path` instead of `filePath`), so this file has both entry points: V1 (1.18.29 or newer) calls `server()`, V2 calls `setup()`. It forwards the same scripts through the explicit-override interface (no stdin); a non-zero exit blocks the tool call.

```js
// .opencode/plugins/sdd-hooks.js — forwards SDD hook scripts (kit-provided, adapt paths)
import { execFileSync } from "node:child_process"

const HOOKS = ".opencode/hooks"
const GUARDS = ["block-implementation-before-approval.sh", "validate-spec-before-status-change.sh", "spec-drift.sh"]

const run = (script, env, directory) => {
  try {
    execFileSync("bash", [`${HOOKS}/${script}`], {
      cwd: directory, env: { ...process.env, SDD_PROJECT_DIR: directory, SDD_HOOK_OUTPUT: "plain", ...env },
      stdio: ["ignore", "pipe", "pipe"],
    })
  } catch (e) {
    return String(e.stderr || e.message)
  }
}

// The edit as SDD_HOOK_* variables, or undefined when the tool doesn't edit files.
const edit = (tool, args = {}) => {
  if (["patch", "apply_patch"].includes(tool)) return { SDD_HOOK_COMMAND: args.patchText ?? "" }
  if (["write", "edit"].includes(tool))
    return { SDD_HOOK_FILE: args.path ?? args.filePath ?? "", SDD_HOOK_CONTENT: args.content ?? args.newString ?? "" }
}
const before = (tool, args, directory) => {
  const env = edit(tool, args)
  if (!env) return
  for (const script of GUARDS) {
    const reason = run(script, env, directory)
    if (reason) throw new Error(reason)
  }
}
const after = (tool, args, directory) => {
  const env = edit(tool, args)
  if (env) run("targeted-validation.sh", env, directory)
  if (["bash", "shell"].includes(tool))
    run("suggest-failure-learning.sh", { SDD_HOOK_COMMAND: args?.command ?? "", SDD_HOOK_TOOL: "bash" }, directory)
}

export default {
  id: "sdd-hooks",
  async setup(ctx) { // V2
    const directory = ctx.location.directory
    await ctx.tool.hook("execute.before", (event) => before(event.tool, event.input, directory))
    await ctx.tool.hook("execute.after", (event) => after(event.tool, event.input, directory))
  },
  async server({ directory }) { // V1
    return {
      "tool.execute.before": async (input, output) => before(input.tool, output.args, directory),
      "tool.execute.after": async (input) => after(input.tool, input.args, directory),
    }
  },
}
```

Remove the scripts the project didn't install from `GUARDS` and `after`: a missing script counts as a block. Advisory output goes nowhere here; surface it through the client API if the team wants it in the conversation. The compaction hooks are not wired.

Approval by word is not wired: the `prompt` hook can rewrite a prompt but has no way to reject it (docs 2026-12-30), so the developer approves with `scripts/approve.sh`.

## Warning

Hook JSON shape, event names and tool names used in matchers evolve with each harness's versions. During onboarding, verify the current local documentation or installed version before finalizing the wiring, and record the harness and version in `decisions/answers.md`.
