#!/usr/bin/env bash
set -euo pipefail

# Example hook script (PreToolUse on file edits; exit 2 blocks).
# Adapt this script to the project's real task storage and source directories.
# Approval is a record in specs/<slug>/approval.json, written only by a human
# with scripts/approve.sh. Implementation edits are allowed when a task marked
# human_approved or in_progress in tasks.json has such a record; they are
# blocked when SDD tasks are waiting for approval, or claim approval without a
# record. Edits to spec files (specs/, tasks.json, history.md, etc.) are always
# allowed, and so are the paths tagged [review-only] in
# scripts/protected-paths.txt: the executable acceptance tests, which are
# written before approval and locked by its hash. Whether the record still matches the spec, and the scope, are
# checked by scripts/check.sh (Stop hook and CI).
#
# Harness-neutral: works from the hook payload of Claude Code, Codex, Cursor
# and Antigravity, or with the file path as the first argument / SDD_HOOK_FILE.
#
# KNOWN LIMITATION (deliberate, to keep the example simple): the guard is
# project-wide, not per-task. One approved active task opens implementation
# edits for the whole project; check.sh's scope check is what ties each change
# to its task.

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

TASKS_FILE="$sdd_project_dir/tasks.json"

if [[ ! -f "$TASKS_FILE" ]]; then
  exit 0
fi

# SDD spec/config files, editable during spec_draft and spec_ready whatever the
# task status. The harness directory (.claude, .codex, .cursor, .opencode,
# .agents) is always allowed.
is_spec_file() {
  case "$1" in
    */specs/*|*/tasks.json|*/history.md|*/open-questions.md|*/requirements.md|\
    */design.md|*/tasks.md|*/assumptions.md|*/acceptance-tests.md|*/review.md|\
    */.claude/*|*/.codex/*|*/.cursor/*|*/.opencode/*|*/.agents/*|*/AGENTS.md|*/CLAUDE.md)
      return 0 ;;
  esac
  return 1
}

# Executable acceptance tests are drafted with the spec, before approval.
BAR_LIB="$sdd_project_dir/scripts/sdd-bar.sh"
PROTECTED_LIST="$sdd_project_dir/scripts/protected-paths.txt"
REVIEW_ONLY=""
if [[ -f "$BAR_LIB" && -f "$PROTECTED_LIST" ]]; then
  # shellcheck source=/dev/null
  . "$BAR_LIB"
  REVIEW_ONLY=$(sdd_protected "$PROTECTED_LIST" 2>/dev/null | awk -F'\t' '$2 == "review-only" { print $1 }' || true)
fi
is_acceptance_test() {
  local rel="${1#"$sdd_project_dir"/}"
  [[ -n "$REVIEW_ONLY" && "$rel" != /* && "/$rel/" != */../* ]] && sdd_path_in "$rel" "$REVIEW_ONLY"
}

# A patch may edit several files: one implementation file is enough to need approval.
FILE_PATH=""
while IFS= read -r file; do
  [[ -n "$file" ]] || continue
  if is_spec_file "$file" || is_acceptance_test "$file"; then continue; fi
  FILE_PATH="$file"
  break
done <<< "$sdd_files"
if [[ -n "$sdd_files" && -z "$FILE_PATH" ]]; then exit 0; fi

# If jq is unavailable, warn but do not block. Change this policy if desired.
if ! command -v jq >/dev/null 2>&1; then
  echo "SDD hook warning: jq not found; cannot enforce approval guard." >&2
  exit 0
fi

# Spec folders of active tasks (human_approved / in_progress).
ACTIVE_DIRS=$(jq -r '.tasks[]? | select(.sdd != false and (.status == "human_approved" or .status == "in_progress"))
  | (.spec_path // ("specs/" + (.slug // ""))) | sub("/+$"; "")' "$TASKS_FILE" 2>/dev/null | tr -d '\r' || true)
while IFS= read -r dir; do
  [[ -n "$dir" ]] || continue
  if jq -e 'type == "array" and length > 0' "$sdd_project_dir/$dir/approval.json" >/dev/null 2>&1; then
    exit 0
  fi
done <<< "$ACTIVE_DIRS"

WAITING=$(jq '[.tasks[]? | select(.sdd != false and (.status == "pending" or .status == "spec_draft" or .status == "spec_ready"))] | length' "$TASKS_FILE")

if [[ -n "$ACTIVE_DIRS" || "$WAITING" -gt 0 ]]; then
  sdd_block "Blocked by SDD policy: no SDD task has an approval record (specs/<slug>/approval.json), so implementation can't start. File attempted: ${FILE_PATH:-unknown}. Only spec files (specs/, tasks.json, history.md, the harness directory) and executable acceptance tests may change until the developer approves. Stop and end with: To approve: type \`approve <slug>\` in the chat (where the approval hook is installed), or run \`scripts/approve.sh <slug>\` in a terminal."
fi

exit 0
