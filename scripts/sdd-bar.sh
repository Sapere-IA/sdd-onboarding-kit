#!/usr/bin/env bash
# sdd-bar.sh — the one implementation of "what the human approves" for a task.
#
# Sourced by scripts/approve.sh, scripts/check.sh and the approve-by-word hook,
# so the hashing and scope rules exist once. Not run on its own. Protected path:
# changing it changes what passes.
#
# The bar of task <slug> (spec folder specs/<slug>/):
#   - specs/<slug>/requirements.md, design.md, acceptance-tests.md (whole files);
#   - every file under each path listed in acceptance-tests.md § Executable tests.
# Hash: UTF-8 text, CRLF -> LF, trailing whitespace stripped per line, every
# line LF-terminated, then SHA-256 (lowercase hex). Keys are repo-relative paths.
# Scope: design.md § Files to change (first-column paths, except rows whose
# Change starts with "Do not change") plus § Documentation targets (the first
# path of each line), as root-anchored globs: leading "/", "*" within one
# segment, "/**" only as a trailing "everything below", a trailing "/" = "/**".
#
# Requires bash 3.2+, awk, find, sort and one of sha256sum, shasum, openssl.

SDD_BAR_DOCS="requirements.md design.md acceptance-tests.md"

sdd_err() { printf '%s\n' "$*" >&2; }

# Print the normalized form of a file on stdout.
sdd_normalize() {
  LC_ALL=C awk '{ sub(/[ \t\r\f\v]+$/, ""); print }' "$1"
}

sdd_sha256_stdin() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum | awk '{ print $1 }'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 | awk '{ print $1 }'
  elif command -v openssl >/dev/null 2>&1; then
    openssl dgst -sha256 | awk '{ print $NF }'
  else
    sdd_err "sdd-bar: no SHA-256 tool found (sha256sum, shasum or openssl)."
    return 1
  fi
}

sdd_hash_file() {
  sdd_normalize "$1" | sdd_sha256_stdin
}

# Print the body of section "## <title>" of a markdown file, HTML comments removed.
sdd_section() {
  local file="$1" title="$2"
  LC_ALL=C awk -v want="## $title" '
    BEGIN { in_sec = 0; in_com = 0 }
    {
      line = $0
      sub(/[ \t\r]+$/, "", line)
      if (line ~ /^## /) { in_sec = (line == want); next }
      if (!in_sec) next
      out = ""
      while (length(line) > 0) {
        if (in_com) {
          e = index(line, "-->")
          if (e == 0) { line = ""; break }
          line = substr(line, e + 3); in_com = 0
        } else {
          s = index(line, "<!--")
          if (s == 0) { out = out line; line = ""; break }
          out = out substr(line, 1, s - 1); line = substr(line, s + 4); in_com = 1
        }
      }
      print out
    }' "$file"
}

# Normalize one path from a spec into a root-anchored glob, or fail.
sdd_glob() {
  local p="$1"
  p="${p#./}"
  case "$p" in /*) ;; *) p="/$p" ;; esac
  case "$p" in */) p="${p}**" ;; esac
  case "$p" in
    *'!'*|*'['*|*'{'*|*' '*|*'..'*) sdd_err "unsupported path pattern: $1"; return 1 ;;
  esac
  local rest="${p%/\*\*}"
  case "$rest" in *'**'*) sdd_err "'**' is allowed only as a trailing '/**': $1"; return 1 ;; esac
  printf '%s\n' "$p"
}

# Print the scope globs of a task, one per line. Fails on a row it cannot read.
sdd_scope() {
  local design="$1" rows docs bad
  rows=$(sdd_section "$design" "Files to change" | LC_ALL=C awk -F'|' '
    /^[ \t]*\|/ {
      n++
      if (n == 1) next                              # header row
      if ($2 ~ /^[ \t:-]*$/ && $3 ~ /^[ \t:-]*$/) next  # separator row
      change = $3; gsub(/^[ \t]+|[ \t]+$/, "", change)
      if (tolower(change) ~ /^do not change/) next
      cell = $2; found = 0
      while (match(cell, /`[^`]+`/)) {
        print substr(cell, RSTART + 1, RLENGTH - 2); found = 1
        cell = substr(cell, RSTART + RLENGTH)
      }
      if (!found) { gsub(/^[ \t]+|[ \t]+$/, "", $2); print "!BAD " $2 }
    }')
  docs=$(sdd_section "$design" "Documentation targets" | LC_ALL=C awk '
    /^[ \t]*$/ { next }
    { line = $0; sub(/^[ \t]*([-*][ \t]+)?/, "", line) }
    tolower(line) ~ /^none( expected)?\.?$/ { next }
    line ~ /^`[^`]+`/ { match(line, /`[^`]+`/); print substr(line, RSTART + 1, RLENGTH - 2); next }
    { print "!BAD " line }')
  bad=$(printf '%s\n%s\n' "$rows" "$docs" | grep '^!BAD ' || true)
  if [ -n "$bad" ]; then
    sdd_err "$design: these lines name no path in backticks:"
    printf '%s\n' "$bad" | sed 's/^!BAD /  /' >&2
    sdd_err "Each Files to change row starts with \`path\`; each Documentation targets line is \`path\` — what, or None."
    return 1
  fi
  printf '%s\n%s\n' "$rows" "$docs" | while IFS= read -r p; do
    [ -n "$p" ] || continue
    sdd_glob "$p" || exit 1
  done | LC_ALL=C sort -u
  return "${PIPESTATUS[0]}"
}

# Print the executable acceptance-test paths listed in acceptance-tests.md.
sdd_test_paths() {
  sdd_section "$1" "Executable tests" | LC_ALL=C awk '
    /^[ \t]*$/ { next }
    { line = $0; sub(/^[ \t]*([-*][ \t]+)?/, "", line) }
    tolower(line) ~ /^none\.?$/ { next }
    line ~ /^`[^`]+`/ { match(line, /`[^`]+`/); p = substr(line, RSTART + 1, RLENGTH - 2); sub(/^\.?\//, "", p); print p; next }
    { print "!BAD " line }'
}

# Print "<repo-relative path>\t<sha256>" for every bar file of a task that
# exists, sorted by path. Fails on a listed test path that does not exist.
# Print the bar files of a task, one per line, unsorted.
sdd_bar_files() {
  local dir="specs/$1" at="specs/$1/acceptance-tests.md" f p
  for f in $SDD_BAR_DOCS; do
    if [ -f "$dir/$f" ]; then printf '%s\n' "$dir/$f"; fi
  done
  [ -f "$at" ] || return 0
  sdd_test_paths "$at" | while IFS= read -r p; do
    if [ "${p#!BAD }" != "$p" ]; then
      sdd_err "$at § Executable tests: no path in backticks: ${p#!BAD }"; exit 1
    fi
    p="${p%/}"
    if [ -d "$p" ]; then find "$p" -type f
    elif [ -f "$p" ]; then printf '%s\n' "$p"
    else sdd_err "$at § Executable tests: not found: $p"; exit 1
    fi
  done
}

sdd_bar_hashes() {
  local f list
  list=$(sdd_bar_files "$1") || return 1
  printf '%s\n' "$list" | LC_ALL=C sort -u | while IFS= read -r f; do
    [ -n "$f" ] || continue
    printf '%s\t%s\n' "$f" "$(sdd_hash_file "$f")"
  done
}

# Print an ERE that matches "/<repo-relative path>" for a root-anchored glob:
# "*" stays within one segment; a trailing "/**" matches the directory and
# everything below it.
sdd_glob_regex() {
  local g="$1" tail=""
  case "$g" in */\*\*) g="${g%/\*\*}"; tail='(/.*)?' ;; esac
  g=$(printf '%s' "$g" | sed -e 's/[].^$+?(){}|\\[]/\\&/g' -e 's/\*/[^\/]*/g')
  printf '^%s%s$' "$g" "$tail"
}

# Print the entries of a protected-paths list (default scripts/protected-paths.txt)
# as "<glob>\t<deny|review-only>", one per line. Fails, naming every bad line,
# when a line leaves the format all readers share: leading "/", no whitespace,
# no "!", "?", "[", "{{", and "**" only as a trailing "/**".
sdd_protected() {
  local file="${1:-scripts/protected-paths.txt}" line n=0 kind bad=0 out=""
  [ -f "$file" ] || { sdd_err "$file not found."; return 1; }
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    line=$(printf '%s' "${line%%#*}" | tr -d '\r' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
    [ -n "$line" ] || continue
    kind=deny
    case "$line" in
      *' [review-only]') kind=review-only; line=$(printf '%s' "${line% \[review-only\]}" | sed 's/[[:space:]]*$//') ;;
    esac
    case "$line" in
      /*) ;;
      *) sdd_err "$file:$n: '$line' must start with '/' (root-anchored)."; bad=1; continue ;;
    esac
    case "$line" in
      *[[:space:]]*|*'!'*|*'?'*|*'['*|*'{{'*)
        sdd_err "$file:$n: '$line' uses whitespace, '!', '?', '[' or a placeholder."; bad=1; continue ;;
    esac
    if printf '%s' "${line%/\*\*}" | grep -q '\*\*'; then
      sdd_err "$file:$n: '$line': '**' is allowed only as a trailing '/**'."; bad=1; continue
    fi
    out="$out$line"$'\t'"$kind"$'\n'
  done < "$file"
  [ "$bad" -eq 0 ] || return 1
  printf '%s' "$out"
}

# Print the project's CODEOWNERS file, if it has one.
sdd_codeowners() {
  local f
  for f in .github/CODEOWNERS CODEOWNERS docs/CODEOWNERS .gitlab/CODEOWNERS; do
    if [ -f "$f" ]; then printf '%s' "$f"; return 0; fi
  done
  return 1
}

# In CODEOWNERS the last matching line wins. Print "<entry> (line N: <pattern>)"
# for every protected entry whose owners a later line changes. $1 = CODEOWNERS,
# $2 = sdd_protected output, stdin = the repository's files, one per line. Each
# entry is tested with those files plus one made-up path, so it also works
# before any matching file exists. Lines whose pattern is itself an entry don't
# count, and GitLab "[Section]" blocks are separate lists.
sdd_owners_overridden() {
  SDD_ENTRIES="$2" LC_ALL=C awk '
    function regex(p,   re, i, c, anchored, tail) {
      anchored = (substr(p, 1, 1) == "/" || index(substr(p, 1, length(p) - 1), "/") > 0)
      sub(/^\//, "", p)
      tail = "(/.*)?$"
      if (p ~ /\/\*\*$/) { p = substr(p, 1, length(p) - 3); tail = "/.*$" }
      else if (p ~ /\/$/) { p = substr(p, 1, length(p) - 1); tail = "/.*$" }
      else if (p ~ /\/\*$/) tail = "$"
      re = anchored ? "^/" : "^/(.*/)?"
      for (i = 1; i <= length(p); i++) {
        c = substr(p, i, 1)
        if (substr(p, i, 3) == "**/") { re = re "(.*/)?"; i += 2 }
        else if (substr(p, i, 2) == "**") { re = re ".*"; i++ }
        else if (c == "*") re = re "[^/]*"
        else if (c == "?") re = re "[^/]"
        else if (c ~ /[A-Za-z0-9_\/-]/) re = re c
        else if (c == "^" || c == "\\") re = re "\\" c
        else re = re "[" c "]"
      }
      return re tail
    }
    function owners(   i, j, t, n, o, out) {   # sorted, comments dropped
      n = 0
      for (i = 2; i <= NF && $i !~ /^#/; i++) o[++n] = $i
      for (i = 2; i <= n; i++) for (j = i; j > 1 && o[j] < o[j-1]; j--) { t = o[j]; o[j] = o[j-1]; o[j-1] = t }
      out = ""
      for (i = 1; i <= n; i++) out = out " " o[i]
      return out
    }
    function test(e, path,   j) {
      for (j = lines; j > own[e]; j--)
        if (sec[j] == sec[own[e]] && path ~ re[j]) {
          if (own_by[j] != own_by[own[e]] && !(pat[j] in entry)) { print e " (line " num[j] ": " pat[j] ")"; hit[e] = 1 }
          return
        }
    }
    BEGIN {
      n = split(ENVIRON["SDD_ENTRIES"], raw, "\n")
      for (i = 1; i <= n; i++) { split(raw[i], f, "\t"); if (f[1] != "") { list[++m] = f[1]; entry[f[1]] = 1 } }
    }
    { sub(/\r$/, "") }
    NR == FNR {
      if ($0 ~ /^[ \t]*(#|$)/) next
      if ($0 ~ /^[ \t]*\^?\[/) { section = tolower($0); sub(/^[^[]*\[/, "", section); sub(/\].*/, "", section); next }
      lines++; pat[lines] = $1; num[lines] = FNR; sec[lines] = section; own_by[lines] = owners(); re[lines] = regex($1)
      if ($1 in entry && own_by[lines] != "") own[$1] = lines
      next
    }
    { file[++files] = "/" $0 }
    END {
      for (i = 1; i <= m; i++) {
        e = list[i]
        if (!(e in own)) continue          # reported as missing by the caller
        s = e; sub(/\/\*\*$/, "/x", s); gsub(/\*/, "x", s)
        test(e, s)
        r = regex(e)
        for (k = 1; k <= files && !hit[e]; k++) if (file[k] ~ r) test(e, file[k])
      }
    }' "$1" -
}

# Print the high-risk globs of a CODEOWNERS file: the first field of every line
# between "# sdd high-risk: begin" and "# sdd high-risk: end". Same glob dialect
# as the protected-paths list. No block prints nothing; a bad line or a missing
# marker fails.
sdd_high_risk() {
  local file="$1" line g n=0 in=false bad=0 out=""
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    line=$(printf '%s' "$line" | tr -d '\r' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
    case "$line" in
      '# sdd high-risk: begin') if $in; then sdd_err "$file:$n: second high-risk begin marker."; bad=1; fi; in=true; continue ;;
      '# sdd high-risk: end') if ! $in; then sdd_err "$file:$n: high-risk end marker without a begin."; bad=1; fi; in=false; continue ;;
      ''|'#'*) continue ;;
    esac
    $in || continue
    g="${line%%[[:space:]]*}"
    case "$g" in
      /*) ;;
      *) sdd_err "$file:$n: '$g' must start with '/' (root-anchored)."; bad=1; continue ;;
    esac
    case "$g" in
      *'!'*|*'?'*|*'['*|*'{{'*) sdd_err "$file:$n: '$g' uses '!', '?', '[' or a placeholder."; bad=1; continue ;;
    esac
    if printf '%s' "${g%/\*\*}" | grep -q '\*\*'; then
      sdd_err "$file:$n: '$g': '**' is allowed only as a trailing '/**'."; bad=1; continue
    fi
    out="$out$g"$'\n'
  done < "$file"
  if $in; then sdd_err "$file: the high-risk block has no end marker."; bad=1; fi
  [ "$bad" -eq 0 ] || return 1
  printf '%s' "$out"
}

# Print the deny rule for a protected glob in the reference layout's settings
# file: "Edit(<glob>)". In a project settings file "/path" is anchored at the
# folder the session started in (so: start at the repository root), and an Edit rule covers every built-in tool that writes files
# (a "Write(path)" rule matches nothing). Other harnesses: see
# reference/harness-primitives.md, "Protected paths and deny rules".
sdd_deny_rule() { printf 'Edit(%s)' "$1"; }

# True when repo-relative path $1 matches any glob in the newline list $2.
sdd_path_in() {
  local f="/${1#/}" g re
  while IFS= read -r g; do
    [ -n "$g" ] || continue
    re=$(sdd_glob_regex "$g")
    if [[ "$f" =~ $re ]]; then return 0; fi
  done <<SDDEOF
$2
SDDEOF
  return 1
}
