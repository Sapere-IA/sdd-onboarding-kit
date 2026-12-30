#!/usr/bin/env bash
set -uo pipefail

# Stop hook: run scripts/check.sh before the agent stops (exit 2 sends it back).
#
#   - Always runs `check.sh record` (the kit's own checks, no project code).
#     Runs `check.sh all` (also the project's lint/tests/build) only in a
#     remote session (CLAUDE_CODE_REMOTE=true) or when the developer opted in
#     locally (SDD_CHECK_ALL=1 in the wiring), because hooks run unsandboxed.
#   - check.sh exit 0: stop.
#   - check.sh exit 3 (blocked on a human: no approval, or the spec changed):
#     stop, and show the developer what to do. No retry is spent.
#   - check.sh exit 1 (the agent can fix it): the last 80 lines go to stderr
#     and the hook exits 2, so the agent continues and fixes it.
#   - Retry cap: 3 per session. The counter is the only file this hook writes:
#     ${TMPDIR:-/tmp}/sdd-check-<session_id>.tries (hook bookkeeping, not
#     project state). After 3 tries it lets the agent stop and says so; the PR
#     must list any check still failing, and CI fails anyway.
#   - Set the hook timeout to 10 minutes (600 s) in the wiring, or move slow
#     checks to CI.
#
# Harness-neutral: the session ID comes from the payload (see the adapter).
# Fails open (exit 0) when scripts/check.sh is not installed.

# ---- SDD hook adapter (identical in every kit hook; contract: hooks/hooks-policy.md) ----
# Reads the harness payload from stdin (Claude Code, Codex, Cursor and Antigravity shapes) or from
# explicit SDD_HOOK_* variables / a file-path argument, and exposes:
#   sdd_project_dir, sdd_file, sdd_command, sdd_content, sdd_tool, sdd_session, sdd_event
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
[ -n "$sdd_project_dir" ] || sdd_project_dir="$(sdd_jq '.cwd // .workspacePaths[0]? // empty')"
[ -n "$sdd_project_dir" ] || sdd_project_dir="$(pwd)"
sdd_file="${SDD_HOOK_FILE:-${1:-}}"
[ -n "$sdd_file" ] || sdd_file="$(sdd_jq '.tool_input.file_path // .tool_input.notebook_path // .tool_input.path // .file_path // .toolCall.args.TargetFile // empty')"
sdd_command="${SDD_HOOK_COMMAND:-}"
[ -n "$sdd_command" ] || sdd_command="$(sdd_jq '.tool_input.command // .command // .toolCall.args.CommandLine // empty')"
sdd_content="${SDD_HOOK_CONTENT:-}"
[ -n "$sdd_content" ] || sdd_content="$(sdd_jq_multi '.tool_input.content // .tool_input.new_string // .content // .toolCall.args.CodeContent // .toolCall.args.ReplacementContent // (if ((.edits? // null) | type) == "array" and ((.edits | length) > 0) then (.edits | map(.new_string // "") | join("\n")) else empty end)')"
sdd_tool="${SDD_HOOK_TOOL:-}"
[ -n "$sdd_tool" ] || sdd_tool="$(sdd_jq '.tool_name // .toolCall.name // empty')"
sdd_session="${SDD_HOOK_SESSION:-}"
[ -n "$sdd_session" ] || sdd_session="$(sdd_jq '.session_id // .conversationId // .conversation_id // empty')"
sdd_session="${sdd_session:-no-session}"
sdd_event="${SDD_HOOK_EVENT:-}"
[ -n "$sdd_event" ] || sdd_event="$(sdd_jq '.hook_event_name // empty')"
sdd_event="${sdd_event:-Stop}"
# shellcheck disable=SC2329,SC2317  # helper may be unused in a given hook
sdd_block() {  # deny with a reason, then exit
  case "${SDD_HOOK_OUTPUT:-exit}" in
    antigravity) jq -n --arg r "$1" '{decision: "deny", reason: $r}'; exit 0 ;;
    cursor) jq -n --arg r "$1" '{permission: "deny", user_message: $r, agent_message: $r}'; exit 0 ;;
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

check="$sdd_project_dir/scripts/check.sh"
[ -f "$check" ] || exit 0

mode="record"
if [ "${CLAUDE_CODE_REMOTE:-}" = "true" ] || [ "${SDD_CHECK_ALL:-}" = "1" ]; then mode="all"; fi

# Tell the developer something when the agent is allowed to stop.
stop_message() {
  case "${SDD_HOOK_OUTPUT:-exit}" in
    exit|cursor|antigravity)
      if command -v jq >/dev/null 2>&1; then jq -n --arg m "$1" '{systemMessage: $m}'; else printf '%s\n' "$1" >&2; fi ;;
    *) printf '%s\n' "$1" >&2 ;;
  esac
}

out=$(cd "$sdd_project_dir" && bash "$check" "$mode" 2>&1)
rc=$?
counter="${TMPDIR:-/tmp}/sdd-check-${sdd_session}.tries"

case "$rc" in
  0) rm -f "$counter" 2>/dev/null || true; exit 0 ;;   # the cap counts failures in a row
  3)
    stop_message "SDD check: blocked on you. $(printf '%s\n' "$out" | sed -n '/BLOCKED ON A HUMAN/,/^$/p' | tail -n +2 | tr '\n' ' ')"
    exit 0
    ;;
esac

tries=$(cat "$counter" 2>/dev/null || echo 0)
case "$tries" in ''|*[!0-9]*) tries=0 ;; esac
tries=$((tries + 1))
printf '%s\n' "$tries" > "$counter" 2>/dev/null || true

if [ "$tries" -gt 3 ]; then
  stop_message "SDD check still failing after 3 tries in a row (check.sh $mode, exit $rc). Stopping anyway: list the failing checks in the PR; CI will fail until they pass."
  exit 0
fi

printf '%s\n' "$out" | tail -n 80 >&2
echo "check.sh $mode failed (try $tries of 3). Fix it; don't work around a check. If something blocks you, stop and say what." >&2
exit 2
