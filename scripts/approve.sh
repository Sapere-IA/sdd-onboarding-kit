#!/usr/bin/env bash
# approve.sh — record a human approval of a task's spec.
#
# Usage:
#   scripts/approve.sh <slug> [--kind human|pre-authorized] [--scope GLOB]... [--via command|prompt] [--dry-run]
#
# Run by a human, in a terminal or through the approve-by-word hook (--via prompt).
# Agents never run it: deny rules block the command text, and CODEOWNERS on
# specs/*/approval.json is the real boundary.
#
# Appends one record to specs/<slug>/approval.json (a JSON list):
#   { "kind", "unit", "gate": ["start"], "approver", "approved_at", "via",
#     "hashes": { "<path>": "<sha256>" }, "scope": [ "<root-anchored glob>" ] }
#
#   --kind human (default): the bar must be complete (requirements.md,
#       design.md, acceptance-tests.md); scope comes from design.md, --scope is refused.
#   --kind pre-authorized: for an unattended run (goblin-mode). The task must
#       be in tasks.json; whatever bar exists is hashed (none if no spec yet);
#       scope is --scope, else "/**" (everything except protected paths,
#       which check.sh excludes).
#   --dry-run: validate and print the record that would be written, on stdout
#       only; write nothing. The approve-by-word hook uses it for step 1.
#
# Hashing and scope rules: scripts/sdd-bar.sh. Requires bash, jq and git.
# Exit: 0 recorded; 1 refused (nothing written); 2 usage error.

set -euo pipefail

usage() {
  sed -n '3,4p' "$0" | sed 's/^# \{0,1\}//' >&2
  exit 2
}

script_dir=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=scripts/sdd-bar.sh
. "$script_dir/sdd-bar.sh"

slug="" kind="human" via="command" dry_run=false
scopes=()
while [ $# -gt 0 ]; do
  case "$1" in
    --kind) [ $# -ge 2 ] || usage; kind="$2"; shift 2 ;;
    --scope) [ $# -ge 2 ] || usage; scopes+=("$2"); shift 2 ;;
    --via) [ $# -ge 2 ] || usage; via="$2"; shift 2 ;;
    --dry-run) dry_run=true; shift ;;
    -h|--help) usage ;;
    -*) sdd_err "Unknown option: $1"; usage ;;
    *) [ -z "$slug" ] || usage; slug="$1"; shift ;;
  esac
done
[ -n "$slug" ] || usage

refuse() { sdd_err "approve: $*"; sdd_err "Nothing was recorded."; exit 1; }

case "$kind" in human|pre-authorized) ;; *) refuse "--kind must be human or pre-authorized." ;; esac
case "$via" in command|prompt) ;; *) refuse "--via must be command or prompt." ;; esac
[ "$kind" = "human" ] && [ ${#scopes[@]} -gt 0 ] && refuse "--scope is only for --kind pre-authorized; a human approval takes its scope from design.md."
printf '%s' "$slug" | LC_ALL=C grep -Eq '^[a-z0-9][a-z0-9._-]*$' || refuse "'$slug' is not a task slug (lowercase letters, digits, . _ -)."
[ "$slug" = "claim" ] && refuse "'claim' is a phrase keyword and can't be a task slug."
command -v jq >/dev/null 2>&1 || refuse "jq is required."

root=$(git rev-parse --show-toplevel 2>/dev/null) || refuse "run it inside the project's git repository."
cd "$root"

dir="specs/$slug"
in_tasks=false
if [ -f tasks.json ] && jq -e --arg s "$slug" 'any(.tasks[]?; .slug == $s)' tasks.json >/dev/null 2>&1; then
  in_tasks=true
fi

if [ "$kind" = "human" ]; then
  [ -d "$dir" ] || refuse "no spec folder $dir/."
  for f in $SDD_BAR_DOCS; do
    [ -f "$dir/$f" ] || refuse "$dir/$f is missing; the spec isn't complete."
  done
else
  $in_tasks || refuse "no task '$slug' in tasks.json; add the task before pre-authorizing it."
fi

approver=$(git config user.name || true)
[ -n "$approver" ] || refuse "git config user.name is empty; set it to your name."

hashes=$(sdd_bar_hashes "$slug") || refuse "could not hash the spec."

if [ ${#scopes[@]} -gt 0 ]; then
  scope=$(for s in "${scopes[@]}"; do sdd_glob "$s" || exit 1; done | LC_ALL=C sort -u) || refuse "bad --scope."
elif [ "$kind" = "pre-authorized" ]; then
  scope="/**"
else
  scope=$(sdd_scope "$dir/design.md") || refuse "could not read the scope from $dir/design.md."
  [ -n "$scope" ] || refuse "$dir/design.md names no file to change."
fi

record=$(jq -n \
  --arg kind "$kind" --arg unit "$slug" --arg approver "$approver" \
  --arg at "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg via "$via" \
  --arg hashes "$hashes" --arg scope "$scope" '
  {
    kind: $kind, unit: $unit, gate: ["start"], approver: $approver,
    approved_at: $at, via: $via,
    hashes: ($hashes | split("\n") | map(select(length > 0) | split("\t") | {(.[0]): .[1]}) | add // {}),
    scope: ($scope | split("\n") | map(select(length > 0)))
  }')

if $dry_run; then
  printf '%s\n' "$record" | jq .
  exit 0
fi

file="$dir/approval.json"
mkdir -p "$dir"
if [ -f "$file" ]; then
  jq -e 'type == "array"' "$file" >/dev/null 2>&1 || refuse "$file exists but is not a JSON list; fix it by hand first."
  existing=$(cat "$file")
else
  existing='[]'
fi
tmp="$file.tmp.$$"
trap 'rm -f "$tmp"' EXIT
printf '%s' "$existing" | jq --argjson r "$record" '. + [$r]' > "$tmp"
mv "$tmp" "$file"
trap - EXIT

printf 'Recorded in %s:\n' "$file"
printf '%s\n' "$record" | jq .
echo "Commit $file with the spec; the record check compares these hashes from now on."
