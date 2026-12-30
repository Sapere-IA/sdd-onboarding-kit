#!/usr/bin/env bash
# check.sh — is the SDD record consistent, and (mode all) does the project pass?
#
# Usage:
#   scripts/check.sh [record|all] [--base REF]
#
#   record (default)  the kit's own checks; never runs project code:
#     - structure (scripts/validate-sdd-structure.sh, when installed);
#     - scripts/protected-paths.txt is well formed, and its deny rules
#       (.claude/settings.json) and CODEOWNERS lines are all present, and no
#       later CODEOWNERS line takes a protected path from its owners;
#     - every task with work, approved, or done in this change has an approval record
#       in specs/<slug>/approval.json, and its spec still matches the hashes;
#     - changed files stay inside the approved scope of the tasks they belong to;
#     - a change to a high-risk path (the marked block in CODEOWNERS) belongs to
#       an SDD task, however small it is;
#     - every REQ-… in requirements.md is named in acceptance-tests.md
#       (a test, or a recorded deferral);
#     - no unfilled {{PLACEHOLDER}} in AGENTS.md, tasks.json, history.md,
#       specs/ or decisions/.
#   all               record, then the project's own scripts that exist, in
#                     order: scripts/run-lint.sh, run-tests.sh, run-build.sh,
#                     run-acceptance.sh. Runs project code: CI and cloud
#                     sessions always; locally only when the developer opted in.
#
#                     run-acceptance.sh gets the § Executable tests paths of
#                     the tasks in progress, in review or done. Tests of tasks
#                     waiting for approval are expected to fail and don't run.
#
# Which changes, and which tasks they belong to:
#   - with a base (--base REF, $SDD_BASE_REF, or the PR/MR target in GitHub
#     Actions / GitLab CI): everything changed since the merge base, including
#     uncommitted files; tasks named by "Unit: <id or slug>" commit trailers,
#     else by the branch name <kind>/<id>-<slug>;
#   - without one (local): uncommitted changes; tasks named by the branch, else
#     the tasks tasks.json marks human_approved, in_progress or review, and
#     those set to done since the last commit.
#   Done tasks: one that became done in this change gets every check. One that
#   was already done at the merge base is skipped (it may predate approval
#   records), so it can't cover new work, unless this change adds a new approval
#   record for it: approve it again or use a new task. Locally,
#   where a branch keeps getting fixes after done, its record is checked if it
#   has one.
#   Not work: anything under specs/, tasks.json, history.md, decisions/, the
#   instruction files (AGENTS.md, CLAUDE.md: closing updates them), and the
#   paths listed in any acceptance-tests.md § Executable tests.
#
# Exit: 0 pass · 1 a failure the agent can fix · 3 blocked on a human (no
# approval, the spec changed after approval, a high-risk path changed without a
# task, or a protected file needs a fix). 3 wins over 1; both lists are printed. Requires bash, git and jq; shares its rules with
# scripts/approve.sh through scripts/sdd-bar.sh. Protected path.

set -uo pipefail

mode="record" base="${SDD_BASE_REF:-}"
while [ $# -gt 0 ]; do
  case "$1" in
    record|all) mode="$1"; shift ;;
    --base) [ $# -ge 2 ] || { echo "Usage: scripts/check.sh [record|all] [--base REF]" >&2; exit 2; }; base="$2"; shift 2 ;;
    -h|--help) sed -n '3,4p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Usage: scripts/check.sh [record|all] [--base REF]" >&2; exit 2 ;;
  esac
done

script_dir=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=scripts/sdd-bar.sh
. "$script_dir/sdd-bar.sh"

FIX="" HUMAN="" NOTES=""
fix()   { FIX="$FIX- $*"$'\n'; }
human() { HUMAN="$HUMAN- $*"$'\n'; }
note()  { NOTES="$NOTES- $*"$'\n'; }
approve_line() {
  # shellcheck disable=SC2016  # the backticks are literal markdown
  printf 'To approve: type `approve %s` in the chat (where the approval hook is installed), or run `scripts/approve.sh %s` in a terminal.' "$1" "$1"
}

finish() {
  [ -z "$NOTES" ] || printf 'Notes:\n%s' "$NOTES"
  if [ -n "$HUMAN" ]; then
    printf '\ncheck.sh %s: BLOCKED ON A HUMAN. Stop and report this; the agent cannot fix it:\n%s' "$mode" "$HUMAN"
  fi
  if [ -n "$FIX" ]; then
    printf '\ncheck.sh %s: FAILED. To fix:\n%s' "$mode" "$FIX"
  fi
  if [ -n "$HUMAN" ]; then exit 3; fi
  if [ -n "$FIX" ]; then exit 1; fi
  printf 'check.sh %s: passed.\n' "$mode"
  exit 0
}

command -v git >/dev/null 2>&1 || { fix "git is required."; finish; }
command -v jq >/dev/null 2>&1 || { fix "jq is required (install it; Git Bash or WSL on Windows)."; finish; }
root=$(git rev-parse --show-toplevel 2>/dev/null) || { fix "run inside the project's git repository."; finish; }
cd "$root" || exit 2

# ---- structure ----
if [ -f scripts/validate-sdd-structure.sh ]; then
  harness="${SDD_HARNESS_DIR:-}"
  if [ -z "$harness" ]; then
    for d in .claude .codex .cursor .opencode .agents; do
      if [ -d "$d" ]; then harness="$d"; break; fi
    done
  fi
  skills="${SDD_SKILLS_DIR:-}"
  if [ -z "$skills" ] && [ "$harness" = ".codex" ] && [ -d .agents/skills ]; then skills=".agents/skills"; fi
  if ! out=$(SDD_HARNESS_DIR="${harness:-.claude}" SDD_SKILLS_DIR="${skills:-${harness:-.claude}/skills}" \
      SDD_SKIP_APPROVAL_CHECK=1 SDD_PROJECT_DIR="$root" bash scripts/validate-sdd-structure.sh 2>&1); then
    fix "structure: $(printf '%s' "$out" | tr '\n' ' ')"
  fi
fi

# ---- protected paths: the list, its deny rules and CODEOWNERS agree ----
# Every fix here touches a protected file, which the agent cannot edit: exit 3.
PROT=""
if [ -f scripts/protected-paths.txt ]; then
  if ! PROT=$(sdd_protected scripts/protected-paths.txt 2>&1); then
    human "scripts/protected-paths.txt has lines outside the shared format: $(printf '%s' "$PROT" | tr '\n' ' ')"
    PROT=""
  fi
else
  note "no scripts/protected-paths.txt: no deny rules or CODEOWNERS to keep in sync."
fi
if [ -n "$PROT" ]; then
  # Claude Code, the one harness whose deny rules are verified (reference/harness-primitives.md).
  if [ -f .claude/settings.json ]; then
    if ! deny=$(jq -r '(.permissions.deny // [])[]' .claude/settings.json 2>/dev/null | tr -d '\r'); then
      human ".claude/settings.json is not valid JSON."
    else
      miss="" extra=""
      while IFS=$'\t' read -r g kind; do
        [ -n "$g" ] || continue
        if [ "$kind" = "deny" ]; then
          printf '%s\n' "$deny" | grep -qxF "$(sdd_deny_rule "$g")" || miss="$miss $(sdd_deny_rule "$g")"
        else
          printf '%s\n' "$deny" | grep -qxF "$(sdd_deny_rule "$g")" && extra="$extra $(sdd_deny_rule "$g")"
        fi
      done <<EOF
$PROT
EOF
      if printf '%s' "$PROT" | grep -q '^/scripts/approve\.sh'$'\t'; then
        printf '%s\n' "$deny" | grep -qxF 'Bash(*approve.sh*)' || miss="$miss Bash(*approve.sh*)"
      fi
      [ -z "$miss" ] || human ".claude/settings.json permissions.deny lacks rules for scripts/protected-paths.txt:$miss"
      [ -z "$extra" ] || human ".claude/settings.json denies [review-only] paths, which agents must write before approval; remove:$extra"
    fi
  fi
  for d in .codex .cursor .opencode .agents; do
    [ -d "$d" ] && note "$d: deny rules are not checked for this harness yet (verify them by hand)."
  done
  owners=$(sdd_codeowners || true)
  if [ -z "$owners" ]; then
    note "no CODEOWNERS file: changes to protected paths need no code-owner review."
  else
    miss=""
    while IFS=$'\t' read -r g _; do
      [ -n "$g" ] || continue
      awk -v g="$g" '{ sub(/\r$/, "") } $1 == g && NF >= 2 && $2 !~ /^#/ { found = 1 } END { exit !found }' "$owners" || miss="$miss $g"
    done <<EOF
$PROT
EOF
    [ -z "$miss" ] || human "$owners has no owner line for these scripts/protected-paths.txt entries:$miss"
    over=$(git ls-files | sdd_owners_overridden "$owners" "$PROT")
    [ -z "$over" ] || human "in $owners the last matching line wins, and a later line changes the owners of these protected paths: $(printf '%s' "$over" | paste -sd';' - | sed 's/;/; /g'). Move the protected-path lines below it."
  fi
fi

# ---- high-risk paths: the marked block in CODEOWNERS ----
RISKY=""
if owners=$(sdd_codeowners); then
  if ! RISKY=$(sdd_high_risk "$owners" 2>&1); then
    human "the high-risk block of $owners is malformed: $(printf '%s' "$RISKY" | tr '\n' ' ')"
    RISKY=""
  fi
fi

if [ ! -f tasks.json ]; then
  note "no tasks.json: no SDD tasks to check."
  finish
fi
if ! jq -e '.tasks | type == "array"' tasks.json >/dev/null 2>&1; then
  fix "tasks.json is not valid JSON with a \"tasks\" list."
  finish
fi

# id <TAB> slug <TAB> status <TAB> spec dir, one line per SDD task.
TASKS=$(jq -r '.tasks[] | select(.sdd != false)
  | [(.id // ""), (.slug // ""), (.status // ""), ((.spec_path // ("specs/" + (.slug // ""))) | sub("/+$"; ""))]
  | @tsv' tasks.json | tr -d '\r')

# ---- change set and the tasks it belongs to ----
if [ -z "$base" ] && [ -n "${GITHUB_BASE_REF:-}" ]; then base="origin/$GITHUB_BASE_REF"; fi
if [ -z "$base" ] && [ -n "${CI_MERGE_REQUEST_TARGET_BRANCH_NAME:-}" ]; then base="origin/$CI_MERGE_REQUEST_TARGET_BRANCH_NAME"; fi
branch="${GITHUB_HEAD_REF:-${CI_MERGE_REQUEST_SOURCE_BRANCH_NAME:-$(git rev-parse --abbrev-ref HEAD 2>/dev/null || true)}}"

trailers=""
if [ -n "$base" ]; then
  if ! mb=$(git merge-base "$base" HEAD 2>/dev/null); then
    fix "base '$base' not found or unrelated; fetch it with full history (CI: fetch-depth 0)."
    finish
  fi
  CHANGED=$({ git diff --name-only --no-renames "$mb"; git ls-files --others --exclude-standard; } | LC_ALL=C sort -u)
  trailers=$(git log --format=%B "$mb..HEAD" | sed -n 's/^Unit:[[:space:]]*//p' | tr -d '\r' | sed 's/[[:space:]]*$//' | LC_ALL=C sort -u)
elif git rev-parse --verify -q HEAD >/dev/null; then
  CHANGED=$({ git diff --name-only --no-renames HEAD; git ls-files --others --exclude-standard; } | LC_ALL=C sort -u)
else
  CHANGED=$(git ls-files -co --exclude-standard | LC_ALL=C sort -u)
fi

# slug <TAB> status at the merge base (or the last commit, without a base).
OLD=$(git show "${mb:-HEAD}:tasks.json" 2>/dev/null \
  | jq -r '.tasks[]? | [(.slug // ""), (.status // "")] | @tsv' 2>/dev/null | tr -d '\r' || true)
# True when this change appended an approval record to file $1.
approved_again() {
  local before after
  after=$(jq -r 'if type == "array" then length else 0 end' "$1" 2>/dev/null || echo 0)
  before=$(git show "${mb:-HEAD}:$1" 2>/dev/null | jq -r 'if type == "array" then length else 0 end' 2>/dev/null || true)
  [ "${after:-0}" -gt "${before:-0}" ]
}
was_done() { printf '%s\n' "$OLD" | grep -qxF "$1"$'\t'"done"; }

lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }
UNITS=""
if [ -n "$trailers" ]; then
  while IFS= read -r t; do
    [ -n "$t" ] || continue
    s=$(printf '%s\n' "$TASKS" | awk -F'\t' -v t="$(lower "$t")" 'tolower($1) == t || $2 == t { print $2; exit }')
    if [ -n "$s" ]; then UNITS="$UNITS$s"$'\n'; else fix "commit trailer 'Unit: $t' names no task in tasks.json."; fi
  done <<EOF
$trailers
EOF
fi
if [ -z "$UNITS" ] && [ -n "$branch" ] && [ "$branch" != "HEAD" ]; then
  rest=$(lower "${branch#*/}")
  UNITS=$(printf '%s\n' "$TASKS" | awk -F'\t' -v r="$rest" '
    $2 != "" && (r == tolower($1) "-" $2 || r == $2 || (length(r) > length($2) && substr(r, length(r) - length($2)) == "-" $2)) { print $2 }')
  [ -z "$UNITS" ] || UNITS="$UNITS"$'\n'
fi
if [ -z "$UNITS" ] && [ -z "$base" ]; then
  while IFS=$'\t' read -r _ slug status _; do
    case "$status" in
      human_approved|in_progress|review) UNITS="$UNITS$slug"$'\n' ;;
      done) [ -z "$OLD" ] || was_done "$slug" || UNITS="$UNITS$slug"$'\n' ;;
    esac
  done <<EOF
$TASKS
EOF
fi
UNITS=$(printf '%s' "$UNITS" | sed '/^$/d' | LC_ALL=C sort -u)

# Paths that are never work: specs, state, history, decisions, instruction files, test paths.
TEST_PATHS="" ACC_PATHS=""
while IFS=$'\t' read -r _ slug status dir; do
  [ -n "$slug" ] && [ -f "$dir/acceptance-tests.md" ] || continue
  paths=$(sdd_test_paths "$dir/acceptance-tests.md" | grep -v '^!BAD ' || true)
  TEST_PATHS="$TEST_PATHS$paths"$'\n'
  case "$status" in in_progress|review|done) ACC_PATHS="$ACC_PATHS$paths"$'\n' ;; esac
done <<EOF
$TASKS
EOF
WORK=""
while IFS= read -r f; do
  [ -n "$f" ] || continue
  case "$f" in specs/*|tasks.json|history.md|decisions/*|AGENTS.md|CLAUDE.md) continue ;; esac
  in_tests=false
  while IFS= read -r p; do
    p="${p%/}"
    [ -n "$p" ] || continue
    if [ "$f" = "$p" ] || [ "${f#"$p"/}" != "$f" ]; then in_tests=true; break; fi
  done <<EOF
$TEST_PATHS
EOF
  $in_tests || WORK="$WORK$f"$'\n'
done <<EOF
$CHANGED
EOF
WORK=$(printf '%s' "$WORK" | sed '/^$/d')

is_unit() { printf '%s\n' "$UNITS" | grep -qxF "$1"; }

# ---- per-task: approval record, hashes, traceability ----
SCOPE="" PRE_AUTH_WIDE=false
while IFS=$'\t' read -r id slug status dir; do
  [ -n "$slug" ] || continue
  rec="$dir/approval.json"
  named=false
  if is_unit "$slug" && [ -n "$WORK" ]; then named=true; fi
  finished=false
  if [ "$status" = "done" ]; then
    if was_done "$slug"; then
      $named || continue
      if [ -n "$base" ] && ! approved_again "$rec"; then
        human "$slug ($id): this change has work for it, but the task was already done before this change, so its approval doesn't cover new work. Reopen it (spec_draft, then a new approval) or name another task. $(approve_line "$slug")"
        continue
      fi
      [ -f "$rec" ] || continue
    elif [ -z "$OLD" ] && ! $named; then
      continue  # tasks.json is new here: imported history, not work of this change
    fi
    finished=true
  fi
  has_record=false
  if [ -f "$rec" ]; then
    if jq -e 'type == "array" and length > 0 and all(.[]; type == "object" and (.hashes | type) == "object" and (.scope | type) == "array")' "$rec" >/dev/null 2>&1; then
      has_record=true
    elif ! jq -e 'type == "array" and length == 0' "$rec" >/dev/null 2>&1; then
      human "$slug: $rec is not a list of approval records; a human must fix or rewrite it with scripts/approve.sh."
      continue
    fi
  fi
  active=$finished
  case "$status" in human_approved|in_progress|review) active=true ;; esac

  if $active || $named; then
    if ! $has_record; then
      why="status is $status"; $named && why="this change has work for it"
      human "$slug ($id): $why, but there is no approval record. $(approve_line "$slug")"
      continue
    fi
    recorded=$(jq -r 'last.hashes | to_entries[] | "\(.key)\t\(.value)"' "$rec" | tr -d '\r' | LC_ALL=C sort)
    if [ -n "$recorded" ]; then
      if ! current=$(sdd_bar_hashes "$slug" 2>&1); then
        fix "$slug: can't hash the spec: $(printf '%s' "$current" | tr '\n' ' ')"
      elif [ "$current" != "$recorded" ]; then
        changed_files=$(diff <(printf '%s\n' "$recorded") <(printf '%s\n' "$current") | sed -n 's/^[<>] //p' | cut -f1 | LC_ALL=C sort -u | tr '\n' ' ')
        human "$slug: the spec changed after approval ($changed_files). Set the task back to spec_draft and ask for a new approval. $(approve_line "$slug")"
      fi
    else
      for f in $SDD_BAR_DOCS; do
        if [ ! -f "$dir/$f" ]; then
          fix "$slug: pre-authorized without a spec, and $dir/$f is still missing."
        elif [ -n "$base" ] && ! printf '%s\n' "$CHANGED" | grep -qxF "$dir/$f"; then
          fix "$slug: pre-authorized without a spec, so $dir/$f must be in this PR for review."
        fi
      done
    fi
    if $named; then
      SCOPE="$SCOPE$(jq -r 'last.scope[]' "$rec" | tr -d '\r')"$'\n'
      if jq -e 'last.scope | index("/**")' "$rec" >/dev/null 2>&1; then PRE_AUTH_WIDE=true; fi
    fi
  elif $has_record && [ -n "$(jq -r 'last.hashes | length | select(. > 0)' "$rec")" ]; then
    recorded=$(jq -r 'last.hashes | to_entries[] | "\(.key)\t\(.value)"' "$rec" | tr -d '\r' | LC_ALL=C sort)
    current=$(sdd_bar_hashes "$slug" 2>/dev/null || true)
    [ "$current" = "$recorded" ] || note "$slug: the spec changed after its last approval; it needs a new one before work starts."
  fi

  case "$status" in
    spec_ready|human_approved|in_progress|review|done)
      if [ -f "$dir/requirements.md" ]; then
        for req in $(LC_ALL=C grep -oE '^REQ-[A-Za-z0-9_-]*[A-Za-z0-9]:' "$dir/requirements.md" | tr -d ':' | LC_ALL=C sort -u); do
          if [ ! -f "$dir/acceptance-tests.md" ] || ! LC_ALL=C grep -qE "(^|[^A-Za-z0-9-])$req([^A-Za-z0-9-]|$)" "$dir/acceptance-tests.md"; then
            fix "$slug: $req has no acceptance test and no recorded deferral in $dir/acceptance-tests.md."
          fi
        done
      fi
      ;;
  esac
done <<EOF
$TASKS
EOF

# ---- high-risk paths need a task, whatever the change was classified as ----
if [ -n "$WORK" ] && [ -n "$RISKY" ]; then
  HIT=""
  while IFS= read -r f; do
    if [ -n "$f" ] && sdd_path_in "$f" "$RISKY"; then HIT="$HIT $f"; fi
  done <<EOF
$WORK
EOF
  if [ -n "$HIT" ] && [ -z "$UNITS" ]; then
    human "high-risk paths changed without an SDD task:$HIT. SDD can't be skipped for these paths: create the task and its spec, get it approved, and name it in the commits ('Unit: <task id>')."
  elif [ -n "$HIT" ]; then
    note "high-risk paths changed:$HIT. The review needs the adversarial second pass, recorded in review.md."
  fi
fi

# ---- scope ----
if [ -n "$WORK" ]; then
  if [ -z "$UNITS" ]; then
    if [ -n "$base" ]; then
      note "this change names no task (no 'Unit:' trailer, and the branch names none); it is checked as non-SDD work."
    fi
  elif [ -n "$(printf '%s' "$SCOPE" | tr -d '[:space:]')" ]; then
    PROTECTED=$(printf '%s' "$PROT" | awk -F'\t' '$2 == "deny" { print $1 }')
    NARROW=$(printf '%s\n' "$SCOPE" | grep -vxF '/**' || true)
    OUT=""
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      if sdd_path_in "$f" "$NARROW"; then continue; fi
      if $PRE_AUTH_WIDE && ! sdd_path_in "$f" "$PROTECTED"; then continue; fi
      OUT="$OUT $f"
    done <<EOF
$WORK
EOF
    if [ -n "$OUT" ]; then
      case "$OUT " in
        *"/sdd-kit-manifest.json "*) note "this change also carries an SDD kit update. If the update sits on its own branch, don't undo its files: merge that branch first, or until then compare with it (--base <update branch>)." ;;
      esac
      fix "out of scope for $(printf '%s' "$UNITS" | paste -sd, - | sed 's/,/, /g'):$OUT. Undo these edits by editing the files back, or, if the work needs them, stop and ask for a new approval with a wider scope (add them to design.md § Files to change). Never widen the scope yourself."
    fi
  fi
fi

# ---- placeholders ----
ph=$(git ls-files -co --exclude-standard -- AGENTS.md CLAUDE.md tasks.json history.md 'specs/*.md' 'decisions/*.md' 2>/dev/null \
  | grep -v '/templates/' | while IFS= read -r f; do
      [ -f "$f" ] && LC_ALL=C grep -lE '\{\{[A-Z0-9_]+\}\}' "$f" 2>/dev/null
    done)
if [ -n "$ph" ]; then
  fix "unfilled {{PLACEHOLDER}} tokens in: $(printf '%s' "$ph" | tr '\n' ' ')"
fi

# ---- all: the project's own checks ----
if [ "$mode" = "all" ]; then
  if [ -n "$HUMAN" ]; then
    note "project checks not run: the record is blocked on a human (run them after the approval)."
  else
    ran=false
    for step in run-lint run-tests run-build run-acceptance; do
      [ -f "scripts/$step.sh" ] || continue
      ran=true
      args=()
      if [ "$step" = "run-acceptance" ]; then
        while IFS= read -r p; do
          if [ -n "$p" ] && [ -e "$p" ]; then args+=("$p"); fi
        done <<EOF
$(printf '%s' "$ACC_PATHS" | LC_ALL=C sort -u)
EOF
        if [ "${#args[@]}" -eq 0 ]; then
          note "scripts/run-acceptance.sh not run: no task in progress, in review or done lists executable tests."
          continue
        fi
      fi
      echo "== scripts/$step.sh"
      bash "scripts/$step.sh" ${args[@]+"${args[@]}"}
      rc=$?
      [ "$rc" -eq 0 ] || fix "scripts/$step.sh failed (exit $rc); see its output above."
    done
    $ran || note "mode all: none of scripts/run-lint.sh, run-tests.sh, run-build.sh, run-acceptance.sh exists."
  fi
fi

finish
