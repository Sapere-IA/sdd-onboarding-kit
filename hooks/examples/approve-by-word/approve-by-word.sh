#!/usr/bin/env bash
set -euo pipefail

# Approve-by-word hook (prompt-submit; the only kit hook that writes project
# files). Off by default; see README.md for what it writes and how to wire it.
#
# The developer approves a task by typing, as the whole chat message:
#   approve <slug>          or   pre-authorize <slug>          (step 1)
#   approve <slug> <code>   or   pre-authorize <slug> <code>   (step 2)
# Step 1 validates the spec with `scripts/approve.sh --dry-run`, blocks the
# prompt and shows only the developer a summary, the scope, short hashes and
# a one-time code. Step 2 checks the code (same session, within 10 minutes,
# at most 3 wrong tries) and that the bar did not change since step 1, then
# runs `scripts/approve.sh --via prompt` and lets the message through, so the
# agent learns of the record. The code never reaches the agent before it is
# spent: harnesses also fire this event on prompts no human typed (scheduled
# tasks, loops, subagent reports, other sessions).
#
# Keywords and code ignore case; the slug is exact; whitespace is collapsed.
# A message of at most 3 words starting with `approve` or `pre-authorize`
# that matches neither step is blocked with the right phrase. Anything longer
# passes through untouched.
#
# Writes: specs/<slug>/approval.json (through scripts/approve.sh) and the
# pending file ${TMPDIR:-/tmp}/sdd-approve-<session_id>.pending (the code's
# SHA-256 only, never the code). Requires bash, jq, git.
#
# Output: SDD_HOOK_OUTPUT=exit (default; Claude Code, Codex) prints
# {"decision":"block","reason":…} to block, and systemMessage +
# additionalContext on success; SDD_HOOK_OUTPUT=cursor prints
# {"continue":false,"user_message":…} for the app plus the default block shape for
# the terminal (Cursor has no context output).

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
sdd_event="${sdd_event:-UserPromptSubmit}"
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

ABW_TTL=600     # seconds a code stays valid
ABW_TRIES=3     # wrong codes before the pending approval is discarded
ABW_ALPHABET=ABCDEFGHJKMNPQRSTUVWXYZ23456789   # no 0/O, 1/I/l

abw_block() {  # show $1 to the developer only, drop the prompt, exit
  case "${SDD_HOOK_OUTPUT:-exit}" in
    cursor) jq -n --arg r "$1" '{continue: false, user_message: $r, decision: "block", reason: $r}' ;;
    *) jq -n --arg r "$1" '{decision: "block", reason: $r}' ;;
  esac
  exit 0
}

abw_pass() {  # let the prompt through; $1 to the developer, $2 to the agent
  case "${SDD_HOOK_OUTPUT:-exit}" in
    cursor) jq -n '{continue: true}' ;;
    *) jq -n --arg m "$1" --arg c "$2" \
         '{systemMessage: $m, hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $c}}' ;;
  esac
  exit 0
}

prompt="${SDD_HOOK_PROMPT:-}"
[ -n "$prompt" ] || prompt="$(sdd_jq_multi '.prompt // empty')"
# Whole message, whitespace collapsed; words in an array.
prompt=$(printf '%s' "$prompt" | tr -s '[:space:]' ' ' | sed -e 's/^ //' -e 's/ $//')
read -r -a words <<< "$prompt" || true
[ "${#words[@]}" -ge 1 ] && [ "${#words[@]}" -le 3 ] || exit 0
keyword=$(printf '%s' "${words[0]}" | tr '[:upper:]' '[:lower:]')
case "$keyword" in
  approve) kind=human ;;
  pre-authorize) kind=pre-authorized ;;
  *) exit 0 ;;
esac

command -v jq >/dev/null 2>&1 || { echo "approve-by-word: jq not found; the phrase was passed to the agent unchecked." >&2; exit 0; }

cd "$sdd_project_dir"
approve="scripts/approve.sh"
howto="Type \`$keyword <slug>\` as the whole message, or run \`scripts/approve.sh <slug>$( [ "$kind" = human ] || printf ' --kind pre-authorized')\` in a terminal."

# Tasks waiting for this kind of approval, to name in a near-miss message.
waiting() {
  [ -f tasks.json ] || return 0
  jq -r --arg k "$kind" '.tasks[]? | select(.sdd != false)
    | select(if $k == "human" then .status == "spec_ready" else (.status != "done" and .status != "rejected") end)
    | .slug // empty' tasks.json 2>/dev/null | tr -d '\r' | sed 's/^/  /' | head -n 10
}

near_miss() {  # $1 = what was wrong
  local list; list=$(waiting)
  abw_block "Not recorded: $1
$howto${list:+

Waiting for approval:
$list}"
}

slug="${words[1]:-}"
[ -n "$slug" ] || near_miss "no task named."
printf '%s' "$slug" | LC_ALL=C grep -Eq '^[a-z0-9][a-z0-9._-]*$' \
  || near_miss "'$slug' is not a task slug (lowercase letters, digits, . _ -)."
[ -f "$approve" ] && [ -f scripts/sdd-bar.sh ] \
  || abw_block "Not recorded: $approve is not installed in this project, so approval by word can't work here."
# shellcheck source=/dev/null
. scripts/sdd-bar.sh

safe_session=$(printf '%s' "$sdd_session" | tr -c 'A-Za-z0-9._-' '_')
[ "$sdd_session" != "no-session" ] \
  || abw_block "Not recorded: this harness gave no session id, so the hook can't tie the code to this chat. Run \`scripts/approve.sh $slug$( [ "$kind" = human ] || printf ' --kind pre-authorized')\` in a terminal."
pending="${TMPDIR:-/tmp}"
pending="${pending%/}/sdd-approve-$safe_session.pending"

# Run approve.sh --dry-run; on success set $preview (the record) and $bar (its
# hashes' fingerprint); on failure block with its message.
dry_run() {
  local err
  err=$(mktemp)
  if ! preview=$(bash "$approve" "$slug" --kind "$kind" --via prompt --dry-run 2>"$err"); then
    local msg; msg=$(cat "$err"); rm -f "$err"
    if [ ! -d "specs/$slug" ] && ! jq -e --arg s "$slug" 'any(.tasks[]?; .slug == $s)' tasks.json >/dev/null 2>&1; then
      near_miss "no task '$slug'."
    fi
    abw_block "Not recorded: $msg"
  fi
  rm -f "$err"
  bar=$(printf '%s' "$preview" | jq -cS '.hashes' | sdd_sha256_stdin)
}

pending_get() { sed -n "s/^$1=//p" "$pending" 2>/dev/null | head -n 1; }

if [ "${#words[@]}" -eq 2 ]; then
  # ---- step 1: show what is being approved and a one-time code ----
  dry_run
  code=$(LC_ALL=C tr -dc "$ABW_ALPHABET" < /dev/urandom 2>/dev/null | head -c 6 || true)
  [ "${#code}" -eq 6 ] || abw_block "Not recorded: could not generate a code."
  old_umask=$(umask); umask 077
  tmp="$pending.tmp.$$"
  {
    printf 'unit=%s\nkind=%s\nbar=%s\n' "$slug" "$kind" "$bar"
    printf 'code=%s\n' "$(printf '%s' "$code" | sdd_sha256_stdin)"
    printf 'expires=%s\ntries=0\n' "$(( $(date +%s) + ABW_TTL ))"
  } > "$tmp"
  mv "$tmp" "$pending"
  umask "$old_umask"

  req="specs/$slug/requirements.md"
  title="" reqs=""
  if [ -f "$req" ]; then
    title=$(sed -n '1{/^---$/!q;};2,/^---$/{s/^title:[[:space:]]*//p;}' "$req" | head -n 1 | sed 's/^Requirements[[:space:]]*[—:-][[:space:]]*//')
    reqs=$(LC_ALL=C grep -E '^(REQ|NFR)-[0-9]+:' "$req" | cut -c1-110 | sed 's/^/  /' || true)
  fi
  [ -n "$title" ] || title=$(jq -r --arg s "$slug" '.tasks[]? | select(.slug == $s) | .title // empty' tasks.json 2>/dev/null | head -n 1)
  scope=$(printf '%s' "$preview" | jq -r '.scope[]' | sed 's/^/  /')
  [ "$kind" = human ] || scope=$(printf '%s' "$scope" | sed 's|^  /\*\*$|  /** (everything except protected paths)|')
  hashes=$(printf '%s' "$preview" | jq -r '.hashes | to_entries[] | "  \(.value[0:8])  \(.key)"')
  verb="Approve"; [ "$kind" = human ] || verb="Pre-authorize (unattended run)"
  abw_block "$verb $slug? Nothing is recorded yet.
${title:+$title
}${reqs:+
Requirements:
$reqs
}
Scope (files the task may change):
$scope

What you approve (short hashes):
${hashes:-  none yet (no spec)}

To confirm within $((ABW_TTL / 60)) minutes, type exactly:
  $keyword $slug $code"
fi

# ---- step 2: check the code, then record ----
code=$(printf '%s' "${words[2]}" | tr '[:lower:]' '[:upper:]')
[ -f "$pending" ] \
  || abw_block "Not recorded: no approval is waiting in this chat. Type \`$keyword $slug\` first."
if [ "$(pending_get unit)" != "$slug" ] || [ "$(pending_get kind)" != "$kind" ]; then
  abw_block "Not recorded: the code waiting in this chat is for \`$( [ "$(pending_get kind)" = human ] && echo approve || echo pre-authorize) $(pending_get unit)\`. Type \`$keyword $slug\` to start over."
fi
if [ "$(date +%s)" -ge "$(pending_get expires)" ]; then
  rm -f "$pending"
  abw_block "Not recorded: the code expired. Type \`$keyword $slug\` again."
fi
if [ "$(printf '%s' "$code" | sdd_sha256_stdin)" != "$(pending_get code)" ]; then
  tries=$(( $(pending_get tries) + 1 ))
  if [ "$tries" -ge "$ABW_TRIES" ]; then
    rm -f "$pending"
    abw_block "Not recorded: wrong code $ABW_TRIES times, so the code was discarded. Type \`$keyword $slug\` again."
  fi
  sed "s/^tries=.*/tries=$tries/" "$pending" > "$pending.tmp.$$" && mv "$pending.tmp.$$" "$pending"
  left=$((ABW_TRIES - tries)); [ "$left" -eq 1 ] && left="1 try" || left="$left tries"
  abw_block "Not recorded: wrong code ($left left)."
fi
want_bar=$(pending_get bar)
rm -f "$pending"   # the code is spent from here on, whatever happens
dry_run
[ "$bar" = "$want_bar" ] \
  || abw_block "Not recorded: the spec changed since you asked, so this is not what you were shown. Type \`$keyword $slug\` again."

err=$(mktemp)
if ! bash "$approve" "$slug" --kind "$kind" --via prompt >/dev/null 2>"$err"; then
  msg=$(cat "$err"); rm -f "$err"
  abw_block "Not recorded: $msg"
fi
rm -f "$err"
record=$(jq -c '.[-1]' "specs/$slug/approval.json")
what="approved"; [ "$kind" = human ] || what="pre-authorized for an unattended run"
abw_pass "Recorded: $slug $what, in specs/$slug/approval.json. Commit it with the spec." \
  "The developer $what task $slug by word (approve-by-word hook, two steps with a one-time code; the code in their message is spent). The hook appended this record to specs/$slug/approval.json: $record. Do not edit that file. Follow the SDD task state machine (§ Approval): read the record, update the task status, and commit approval.json with the spec."
