#!/usr/bin/env bash
set -euo pipefail

# Spec-drift hook (example, disabled by default).
#
# Detects edits outside the approved task's scope. The scope is the "scope"
# list of the latest record in specs/<slug>/approval.json of each active task
# (human_approved or in_progress in tasks.json), which scripts/approve.sh
# copies from design.md. It is a fast local warning; check.sh record is the
# real scope check. Wired to the pre-edit event of the
# harness (PreToolUse with matcher Edit|Write in Claude Code/Codex, and the
# equivalents in hooks/settings-snippets.md).
#
# Strictness (DRIFT_MODE environment variable, default below):
#   warn (default) - allow the edit but tell the agent it drifted from the
#                    approved scope.
#   block          - deny the edit with the reason; the fix is to update
#                    the design/spec and the task's scope first.
#
# Fails open (allows, no output) when jq, tasks.json, active approved
# tasks, or approval records are missing — no scope recorded means nothing
# to enforce.

DRIFT_MODE="${DRIFT_MODE:-warn}"

# ---- SDD hook adapter (identical in every kit hook; contract: hooks/hooks-policy.md) ----
# Reads the harness payload from stdin (Claude Code, Codex, Cursor and Antigravity shapes) or from
# explicit SDD_HOOK_* variables / a file-path argument, and exposes:
#   sdd_project_dir, sdd_file, sdd_files, sdd_command, sdd_content, sdd_tool, sdd_session, sdd_event
# Paths are absolute. One patch can edit several files: sdd_files has them all, one per line, and
# sdd_file the first.
# Output helpers: sdd_block "<reason>" (deny + exit) and sdd_context "<text>" (advisory), formatted
# per SDD_HOOK_OUTPUT: exit (default: Claude Code / Codex / Cursor), cursor, antigravity, plain.
sdd_input=""
if [ ! -t 0 ]; then sdd_input="$(cat)"; fi
sdd_jq() {  # $1 = jq filter; prints the first line of the result, or nothing; never fails
  local out=""
  if [ -n "$sdd_input" ] && command -v jq >/dev/null 2>&1; then
    out="$(printf '%s' "$sdd_input" | jq -r "$1" 2>/dev/null | tr -d '\r' | head -n 1)" || true
  fi
  printf '%s' "$out"
  return 0
}
sdd_jq_multi() {  # like sdd_jq but keeps every line (file contents)
  local out=""
  if [ -n "$sdd_input" ] && command -v jq >/dev/null 2>&1; then
    out="$(printf '%s' "$sdd_input" | jq -r "$1" 2>/dev/null | tr -d '\r')" || true
  fi
  printf '%s' "$out"
  return 0
}
sdd_project_dir="${SDD_PROJECT_DIR:-${CLAUDE_PROJECT_DIR:-${CURSOR_PROJECT_DIR:-}}}"
[ -n "$sdd_project_dir" ] || sdd_project_dir="$(sdd_jq '.workspaceRoot // .cwd // .workspacePaths[0]? // empty')"
[ -n "$sdd_project_dir" ] || sdd_project_dir="$(pwd)"
sdd_file="${SDD_HOOK_FILE:-${1:-}}"
[ -n "$sdd_file" ] || sdd_file="$(sdd_jq '.tool_input.file_path // .tool_input.notebook_path // .tool_input.path // .file_path // .toolInput.file_path? // .toolInput.path? // .toolCall.args.TargetFile // empty')"
sdd_command="${SDD_HOOK_COMMAND:-}"
[ -n "$sdd_command" ] || sdd_command="$(sdd_jq '.tool_input.command // .command // .toolInput.command? // .toolCall.args.CommandLine // empty')"
sdd_content="${SDD_HOOK_CONTENT:-}"
[ -n "$sdd_content" ] || sdd_content="$(sdd_jq_multi '.tool_input.content // .tool_input.new_string // .content // .toolInput.content? // .toolInput.new_string? // .toolCall.args.CodeContent // .toolCall.args.ReplacementContent // (if ((.edits? // null) | type) == "array" and ((.edits | length) > 0) then (.edits | map(.new_string // "") | join("\n")) else empty end)')"
sdd_cwd="$(sdd_jq '.cwd // empty')"
sdd_abs() {  # print path $1 as an absolute path
  case "$1" in ""|/*|[A-Za-z]:*) printf '%s' "$1" ;; *) printf '%s/%s' "${sdd_cwd:-$sdd_project_dir}" "${1#./}" ;; esac
}
sdd_file="$(sdd_abs "$sdd_file")"
sdd_files="$sdd_file"
sdd_patch="${SDD_HOOK_COMMAND:-}"
[ -n "$sdd_patch" ] || sdd_patch="$(sdd_jq_multi '.tool_input.command // .toolInput.command? // empty')"
case "$sdd_patch" in *"*** Begin Patch"*)  # Codex apply_patch, OpenCode patch: the paths are in the text
  if [ -z "$sdd_file" ]; then
    sdd_files="$(printf '%s\n' "$sdd_patch" | sed -n -e 's/^\*\*\* Add File: //p' -e 's/^\*\*\* Update File: //p' \
      -e 's/^\*\*\* Delete File: //p' -e 's/^\*\*\* Move to: //p' \
      | while IFS= read -r f; do sdd_abs "$f"; echo; done)"
    sdd_file="${sdd_files%%$'\n'*}"
    [ -n "$sdd_content" ] || sdd_content="$(printf '%s\n' "$sdd_patch" | sed -n 's/^+//p')"
  fi ;;
esac
sdd_tool="${SDD_HOOK_TOOL:-}"
[ -n "$sdd_tool" ] || sdd_tool="$(sdd_jq '.tool_name // .toolName // .toolCall.name // empty')"
sdd_session="${SDD_HOOK_SESSION:-}"
[ -n "$sdd_session" ] || sdd_session="$(sdd_jq '.session_id // .sessionId // .conversationId // .conversation_id // empty')"
sdd_session="${sdd_session:-no-session}"
sdd_event="${SDD_HOOK_EVENT:-}"
[ -n "$sdd_event" ] || sdd_event="$(sdd_jq '.hook_event_name // .hookEventName // empty')"
sdd_event="${sdd_event:-PreToolUse}"
# shellcheck disable=SC2329,SC2317  # helper may be unused in a given hook
sdd_block() {  # deny with a reason, then exit
  case "${SDD_HOOK_OUTPUT:-exit}" in
    antigravity) jq -n --arg r "$1" '{decision: "deny", reason: $r}'; exit 0 ;;
    cursor)  # both Cursor surfaces: the app reads permission, the terminal decision; exit 2 blocks in both
      jq -n --arg r "$1" '{permission: "deny", user_message: $r, agent_message: $r, decision: "deny", reason: $r}' || true
      printf '%s\n' "$1" >&2; exit 2 ;;
    *) printf '%s\n' "$1" >&2; exit 2 ;;
  esac
}
# shellcheck disable=SC2329,SC2317  # helper may be unused in a given hook
sdd_context() {  # advisory text for the agent; never blocks
  case "${SDD_HOOK_OUTPUT:-exit}" in
    exit) if command -v jq >/dev/null 2>&1; then
            jq -n --arg e "$sdd_event" --arg r "$1" '{hookSpecificOutput: {hookEventName: $e, additionalContext: $r}}'
          else printf '%s\n' "$1"; fi ;;
    cursor) jq -n --arg r "$1" '{permission: "allow", agent_message: $r}' ;;
    *) printf '%s\n' "$1" >&2 ;;
  esac
}
# ---- end SDD hook adapter ----

tasks_file="$sdd_project_dir/tasks.json"

[ -f "$tasks_file" ] || exit 0

if ! command -v jq >/dev/null 2>&1; then
  echo "SDD hook warning: jq not found; spec-drift check skipped." >&2
  exit 0
fi

[ -n "$sdd_file" ] || exit 0

# Union of the scope globs of the latest approval record of every active task.
spec_dirs=$(jq -r '
  .tasks[]?
  | select(.sdd != false and (.status == "human_approved" or .status == "in_progress"))
  | (.spec_path // ("specs/" + (.slug // "")))' "$tasks_file" 2>/dev/null | tr -d '\r' || true)
globs=""
while IFS= read -r spec_dir; do
  record="$sdd_project_dir/${spec_dir%/}/approval.json"
  [ -n "$spec_dir" ] && [ -f "$record" ] || continue
  globs="$globs$(jq -r 'if type == "array" and length > 0 then (last.scope // [])[] else empty end' "$record" 2>/dev/null | tr -d '\r' || true)
"
done <<EOF
$spec_dirs
EOF
[ -n "$(printf '%s' "$globs" | tr -d '[:space:]')" ] || exit 0

# Spec and harness files are always in scope: specs evolve during work and
# the harness must stay editable. Scope globs are root-anchored ("/src/*",
# "/docs/**"). A trailing "/**" becomes "/*", which in a case pattern also
# matches below the directory.
in_scope() {  # $1 = path relative to the project
  local glob pattern
  case "$1" in
    specs/*|tasks.json|history.md|decisions/*|AGENTS.md|CLAUDE.md|.claude/*|.codex/*|.cursor/*|.opencode/*|.agents/*)
      return 0 ;;
  esac
  while IFS= read -r glob; do
    [ -n "$glob" ] || continue
    pattern="${glob%/\*\*}"
    [ "$pattern" = "$glob" ] || pattern="$pattern/*"
    # shellcheck disable=SC2254  # $pattern is intentionally an unquoted pattern
    case "/$1" in
      $pattern) return 0 ;;
    esac
  done <<EOF
$globs
EOF
  return 1
}

# A patch may edit several files: report the first one outside the scope.
rel_path=""
while IFS= read -r file_path; do
  [ -n "$file_path" ] || continue
  rel="${file_path#"$sdd_project_dir"/}"
  if ! in_scope "$rel"; then rel_path="$rel"; break; fi
done <<EOF
$sdd_files
EOF
[ -n "$rel_path" ] || exit 0

globs_list=$(printf '%s' "$globs" | tr '\n' ' ')
reason="Spec drift: \`$rel_path\` is outside the approved scope of the active SDD task(s). Approved scope: $globs_list. If this file is genuinely needed, stop: it goes into design.md § Files to change, and the changed spec needs a new approval."

if [ "$DRIFT_MODE" = "block" ]; then
  sdd_block "$reason"
fi

sdd_context "Warning — $reason"
exit 0
