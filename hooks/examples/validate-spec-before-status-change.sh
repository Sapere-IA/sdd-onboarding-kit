#!/usr/bin/env bash
# PreToolUse hook: blocks edits that move a task to spec_ready in tasks.json
# while the three core spec files for that feature are missing.
#
# Harness-neutral: reads the hook payload of Claude Code, Codex, Cursor or
# Antigravity from stdin, or SDD_HOOK_FILE / SDD_HOOK_CONTENT. State is read
# from tasks.json and the proposed content, never from spec file content.
# Fails open (exit 0 with a warning) when jq is unavailable.
set -euo pipefail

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

if ! command -v jq >/dev/null 2>&1; then
  echo "SDD hook warning: jq not found; cannot validate spec files before status change." >&2
  exit 0
fi

# Only act on edits that target tasks.json.
printf '%s\n' "$sdd_files" | grep -Eq '(^|/)tasks\.json$' || exit 0

# Does the proposed content move anything to spec_ready?
NEW_CONTENT="$sdd_content"
if [[ -z "$NEW_CONTENT" ]] || ! echo "$NEW_CONTENT" | grep -q 'spec_ready'; then
  exit 0
fi

if [[ ! -f "$TASKS_FILE" ]]; then
  exit 0
fi

# For every task that is (or is being moved to) spec_ready, require the three
# core spec files. Slugs are read from the existing tasks.json; for a full-file
# write we also try to parse slugs out of the proposed content itself.
SLUGS=$(jq -r '.tasks[]? | select(.sdd == true) | .slug // empty' "$TASKS_FILE" 2>/dev/null | tr -d '\r' || true)
if echo "$NEW_CONTENT" | jq -e . >/dev/null 2>&1; then
  SLUGS_NEW=$(echo "$NEW_CONTENT" | jq -r '.tasks[]? | select(.status == "spec_ready") | .slug // empty' 2>/dev/null | tr -d '\r' || true)
  SLUGS=$(printf '%s\n%s\n' "$SLUGS" "$SLUGS_NEW" | sort -u)
fi

missing=0
reasons=""
for slug in $SLUGS; do
  [[ -z "$slug" ]] && continue
  # Only enforce for tasks that the new content marks as spec_ready, when we
  # can tell; otherwise check every SDD task slug mentioned alongside spec_ready.
  if echo "$NEW_CONTENT" | jq -e . >/dev/null 2>&1; then
    STATUS=$(echo "$NEW_CONTENT" | jq -r --arg slug "$slug" '.tasks[]? | select(.slug == $slug) | .status // empty' 2>/dev/null | head -1 | tr -d '\r')
    [[ "$STATUS" != "spec_ready" ]] && continue
  fi
  SPEC_DIR="$sdd_project_dir/specs/$slug"
  for file in requirements.md design.md tasks.md; do
    if [[ ! -s "$SPEC_DIR/$file" ]]; then
      reasons="${reasons}Cannot move '$slug' to spec_ready: missing $SPEC_DIR/$file. "
      missing=1
    fi
  done
done

if [[ "$missing" -ne 0 ]]; then
  sdd_block "$reasons"
fi

exit 0
