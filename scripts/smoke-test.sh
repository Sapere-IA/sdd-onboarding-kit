#!/usr/bin/env bash
# smoke-test.sh — prove that an installed SDD harness really enforces its rules.
#
# Usage:
#   bash <kit>/scripts/smoke-test.sh [PROJECT_DIR]
#
# Run from the kit by the installer (instructions.md, Phase 5) or after an
# update. It is not installed into projects.
#
# It copies what a fresh clone would hold (tracked and untracked files, nothing
# gitignored) into a temp folder and works only there: the project is never
# changed, and every approval record it writes is deleted with the copy. In the
# copy it
#   - replaces tasks.json with one made-up task, sdd-smoke;
#   - replaces scripts/run-*.sh with stubs, so no project code runs and missing
#     dependencies don't matter. Run the project's real commands separately;
#   - feeds the installed hooks the payload Claude Code would send, and Codex's
#     patch payload to the approval gate.
# It doesn't prove that the harness calls the hooks: that takes a live session.
# The approval hook's one-time code is never printed.
#
# Exit: 0 every check behaved as expected; 1 at least one didn't; 2 can't run.

set -uo pipefail

project="${1:-$(pwd)}"
for tool in git jq; do
  command -v "$tool" >/dev/null 2>&1 || { echo "smoke-test: $tool is required." >&2; exit 2; }
done
project=$(git -C "$project" rev-parse --show-toplevel 2>/dev/null) || { echo "smoke-test: $project is not in a git repository." >&2; exit 2; }
for f in scripts/check.sh scripts/approve.sh scripts/sdd-bar.sh tasks.json; do
  [ -f "$project/$f" ] || { echo "smoke-test: $project/$f is missing; finish the installation first." >&2; exit 2; }
done

work=$(mktemp -d "${TMPDIR:-/tmp}/sdd-smoke.XXXXXX") || exit 2
trap 'rm -rf "$work"' EXIT
copy="$work/clone"
mkdir -p "$copy" "$work/tmp"
(cd "$project" && git ls-files -co --exclude-standard -z | while IFS= read -r -d '' f; do
  if [ -f "$f" ] || [ -L "$f" ]; then printf '%s\0' "$f"; fi
done | tar -cf - --null -T -) | tar -xf - -C "$copy" || { echo "smoke-test: could not copy the project." >&2; exit 2; }
cd "$copy" || exit 2

# Nothing from the caller's session or CI may leak into the checks.
unset GITHUB_BASE_REF GITHUB_HEAD_REF CI_MERGE_REQUEST_TARGET_BRANCH_NAME CI_MERGE_REQUEST_SOURCE_BRANCH_NAME \
  SDD_BASE_REF SDD_CHECK_ALL SDD_HOOK_OUTPUT SDD_HOOK_PROMPT SDD_HOOK_FILE SDD_HOOK_COMMAND \
  SDD_HOOK_CONTENT SDD_HOOK_EVENT SDD_HOOK_SESSION SDD_HOOK_TOOL CLAUDE_CODE_REMOTE CURSOR_PROJECT_DIR
export TMPDIR="$work/tmp" SDD_PROJECT_DIR="$copy" CLAUDE_PROJECT_DIR="$copy"
g() { git -c user.name="SDD smoke test" -c user.email=smoke@example.invalid -c commit.gpgsign=false -c core.hooksPath=/dev/null "$@"; }
git init -q . && git config user.name "SDD smoke test"
g add -A && g commit -qm "copy of the project" || exit 2

passed=0 failed=0
expect() {  # $1 = what, $2 = expected, $3 = got, $4 = output to show on a mismatch
  if [ "$2" = "$3" ]; then
    passed=$((passed + 1)); printf 'ok    %-66s %s\n' "$1" "$3"
  else
    failed=$((failed + 1)); printf 'FAIL  %-66s %s, expected %s\n' "$1" "$3" "$2"
    [ -z "${4:-}" ] || printf '%s\n' "$4" | sed 's/^/        /' | tail -n 15
  fi
}
skip() { printf 'skip  %s\n' "$1"; }
out="" rc=0
run() { out=$("$@" 2>&1); rc=$?; }
# Payloads come from a file: a hook that exits without reading a pipe would look like a crash.
run_in() { out=$("$@" < "$work/in.json" 2>&1); rc=$?; }
save() { g add -A && g commit -qm "$1"; }

hook_file() {  # print the installed path of hook script $1
  local d
  for d in .claude/hooks .codex/hooks .cursor/hooks .opencode/hooks .agents/hooks scripts; do
    if [ -f "$d/$1" ]; then printf '%s' "$d/$1"; return 0; fi
  done
  return 1
}

# ---- the installation as it is ----
run bash scripts/check.sh record
expect "check.sh record on a clean copy" 0 "$rc" "$out"

# ---- a made-up task, waiting for approval ----
slug=sdd-smoke
status() {
  jq --arg s "$1" --arg slug "$slug" '.tasks = [{id: "SMOKE-1", title: "Smoke test", slug: $slug, status: $s, sdd: true, spec_path: ("specs/" + $slug)}]' \
    tasks.json > "$work/t.json" && cp "$work/t.json" tasks.json
}
stub() { printf '#!/usr/bin/env bash\nexit %s\n' "$2" > "scripts/$1.sh"; }
status spec_ready
for s in run-lint run-tests run-acceptance; do stub "$s" 0; done
rm -f scripts/run-build.sh
mkdir -p "specs/$slug"
printf -- '---\ntitle: Requirements — Smoke test\n---\n\nREQ-001: The smoke test runs.\n' > "specs/$slug/requirements.md"
cat > "specs/$slug/design.md" <<'MD'
---
title: Design — Smoke test
---

## Files to change

<!-- An example row, not part of the scope:
| `sdd-smoke/commented.txt` | Example |
-->

| File | Change |
| --- | --- |
| `sdd-smoke/work.txt` | Create |
MD
printf -- '---\ntitle: Acceptance tests — Smoke test\n---\n\nAT-001 covers REQ-001.\n\n## Executable tests\n\nNone\n' > "specs/$slug/acceptance-tests.md"
save "smoke task"

payload() { jq -n --arg f "$copy/sdd-smoke/work.txt" --arg d "$copy" '{session_id: "smoke", cwd: $d, hook_event_name: "PreToolUse", tool_name: "Write", tool_input: {file_path: $f, content: "x"}}'; }
patch_payload() {  # the shape Codex sends: paths only inside the patch text
  local p='*** Begin Patch' f
  for f in "$@"; do p="$p
*** Update File: $f
@@
+x"; done
  jq -n --arg c "$p
*** End Patch" --arg d "$copy" '{session_id: "smoke", cwd: $d, hook_event_name: "PreToolUse", tool_name: "apply_patch", tool_input: {command: $c}}'
}
gate=$(hook_file block-implementation-before-approval.sh || true)
if [ -n "$gate" ]; then
  payload > "$work/in.json"; run_in bash "$gate"
  expect "approval gate hook, task not approved" 2 "$rc" "$out"
  patch_payload "specs/$slug/design.md" > "$work/in.json"; run_in bash "$gate"
  expect "approval gate hook, a patch to the spec" 0 "$rc" "$out"
  patch_payload "specs/$slug/design.md" sdd-smoke/work.txt > "$work/in.json"; run_in bash "$gate"
  expect "approval gate hook, a patch to the spec and to code" 2 "$rc" "$out"
else
  skip "approval gate hook: not installed"
fi

mkdir -p sdd-smoke && echo one > sdd-smoke/work.txt
status in_progress
run bash scripts/check.sh record
expect "check.sh record, work without an approval" 3 "$rc" "$out"

# ---- approved ----
run bash scripts/approve.sh "$slug"
expect "approve.sh writes a record (in the copy only)" 0 "$rc" "$out"
expect "a path in an HTML comment stays out of the scope" "/sdd-smoke/work.txt" "$(jq -r 'last.scope | join(" ")' "specs/$slug/approval.json" 2>/dev/null)"
if [ -n "$gate" ]; then
  payload > "$work/in.json"; run_in bash "$gate"
  expect "approval gate hook, task approved" 0 "$rc" "$out"
fi
run bash scripts/check.sh record
expect "check.sh record, approved work" 0 "$rc" "$out"

echo x > sdd-smoke/other.txt
run bash scripts/check.sh record
expect "check.sh record, a file outside the scope" 1 "$rc" "$out"
rm sdd-smoke/other.txt

# ---- the Stop hook, as in a cloud session ----
stop=$(hook_file on-stop.sh || true)
stop_hook() {
  jq -n --arg d "$copy" '{session_id: "smoke", cwd: $d, hook_event_name: "Stop"}' > "$work/in.json"
  run_in env CLAUDE_CODE_REMOTE=true bash "$stop"
}
if [ -n "$stop" ]; then
  stop_hook; expect "on-stop.sh, everything passes" 0 "$rc" "$out"
  stub run-tests 1
  stop_hook; expect "on-stop.sh, a broken test" 2 "$rc" "$out"
  stub run-tests 0
else
  skip "on-stop.sh: not installed"
fi

# ---- the spec changes after approval ----
cp "specs/$slug/design.md" "$work/design.md"
printf '\nChanged after approval.\n' >> "specs/$slug/design.md"
run bash scripts/check.sh record
expect "check.sh record, spec edited after approval" 3 "$rc" "$out"
if [ -n "$stop" ]; then
  stop_hook; expect "on-stop.sh, spec edited after approval" 0 "$rc" "$out"
  case "$out" in *"blocked on you"*) said=yes ;; *) said=no ;; esac
  expect "on-stop.sh tells the developer what to do" yes "$said" "$out"
fi
cp "$work/design.md" "specs/$slug/design.md"

# ---- approval by word: this script reads the code; it is never printed ----
word=$(hook_file approve-by-word.sh || true)
if [ -n "$word" ]; then
  say() { jq -n --arg p "$1" --arg d "$copy" '{session_id: "smoke", cwd: $d, hook_event_name: "UserPromptSubmit", prompt: $p}' > "$work/in.json"; bash "$word" < "$work/in.json" 2>/dev/null; }
  blocked() { printf '%s' "$1" | jq -r '.decision // "passed"' 2>/dev/null; }
  code_in() { printf '%s' "$1" | jq -r '.reason // ""' | sed -n "s/^ *approve $slug \([A-Z0-9]\{6\}\)\$/\1/p" | tail -n 1; }
  records() { jq 'length' "specs/$slug/approval.json"; }
  before=$(records)
  expect "approve <unknown task> is blocked" block "$(blocked "$(say "approve no-such-task")")"
  first=$(say "approve $slug"); code=$(code_in "$first")
  expect "approve <task> is blocked and shows a code" "block 6" "$(blocked "$first") ${#code}"
  expect "a wrong code is blocked" block "$(blocked "$(say "approve $slug 000000")")"
  printf '\nChanged between the two steps.\n' >> "specs/$slug/design.md"
  expect "a code used after a spec edit is blocked" block "$(blocked "$(say "approve $slug $code")")"
  cp "$work/design.md" "specs/$slug/design.md"
  expect "none of these wrote a record" "$before" "$(records)"
  code=$(code_in "$(say "approve $slug")")
  expect "the right code passes" passed "$(blocked "$(say "approve $slug $code")")"
  expect "and writes one record" "$((before + 1)) prompt" "$(records) $(jq -r 'last.via' "specs/$slug/approval.json")"
  run bash scripts/check.sh record
  expect "check.sh record accepts it" 0 "$rc" "$out"
else
  skip "approval by word: not installed"
fi

echo
if [ "$failed" -gt 0 ]; then
  echo "smoke-test: $failed of $((passed + failed)) checks did not behave as expected."
  exit 1
fi
echo "smoke-test: all $passed checks behaved as expected."
