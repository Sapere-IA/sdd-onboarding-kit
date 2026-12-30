# SDD onboarding decisions

Use this file during onboarding to record the developer's answers.

## Project

- Project name:
- Project summary:
- Main language/framework:
- Package manager:

## Harness

- Primary harness (Claude Code / Codex CLI / Cursor / OpenCode / Antigravity / other):
- Primary harness directory (`<harness-dir>`):
- Instruction file(s) generated (`AGENTS.md`; `CLAUDE.md` import stub if Claude Code is used):
- Additional harnesses and their directories:
- Concepts not available in the harness and the fallback used (subagents → roles in the main conversation; skills → read on demand; hooks → instruction-only):

## Commands

- Init command:
- Test command:
- Targeted test command:
- Lint command:
- Typecheck command:
- Format command:

## SDD policy

- Scope of SDD:
- Tasks that may skip SDD:
- Human approval required:
- Requirements format:
- Task storage:
- Spec storage:
- History storage:

## State machine

- Statuses:
- Approval transition rule:
- Done transition rule:

## Git policy

- Branch creation:
- Branch naming (default `<kind>/<task-id>-<slug>`):
- Commit policy (SDD commits end with `Unit: <task id>`):
- Pull request policy:

## Hooks

- Enabled hooks:
- Hooks left as examples:
- Hook failure mode:
- Hook wiring file(s) per harness:

## MCPs

- Configured MCPs:
- MCP config file(s) per harness:
- Read-only MCPs:
- Read/write MCPs:
- External task mapping:

## Protected areas

- Protected files:
- Protected directories:
- Requires explicit approval:

## CI and branch rules

- CI host and check file:
- Branch-protection checklist applied (by whom, when):
- Rules left out, and why:

## Autonomy and permissions

- Autonomous workflows allowed:
- Cloud sessions or CI runs for SDD tasks:
- Permission mode recommended, per harness:
- Sandbox recommended (and why):
- Who reviews pull requests:
- Who merges:

## Open TODOs

- TODO:
