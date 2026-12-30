---
name: sdd-update
description: Update this project's SDD harness from the sdd-onboarding-kit, or audit its instruction files. Use when the developer asks to update SDD, sync the harness with the kit, or apply a new kit version, and after switching to a new model (instruction audit).
---

# SDD harness update skill

Bring this project's installed SDD harness up to date with the latest published version of the `sdd-onboarding-kit`, preserving every project-specific adaptation.

For an instruction audit alone, skip the update and go to § Instruction audit; it needs no kit clone.

Kit source: `{{KIT_REPO_URL}}`

## Safety rules (read first)

- Touch only harness files: `AGENTS.md` (SDD sections only, except approved audit edits) and the `CLAUDE.md` stub, every harness directory listed in the manifest's `harness` block (`.claude/`, `.codex/`, `.cursor/`, `.opencode/`, `.agents/`), `scripts/` harness scripts, spec templates, hooks installed by onboarding, `CODEOWNERS`, the SDD check in the CI config and the SDD entries of `.gitignore`, and `specs/` only for format migrations. Never touch product code.
- Never write an approval record or run `scripts/approve.sh`, not even to carry over an old approval.
- Files listed in `scripts/protected-paths.txt` (4.0.0 and later) are not yours to edit: see step 4.
- Every migration step and every adapted-file merge requires developer approval before it is applied. Mechanical refreshes of unmodified verbatim assets may be batched under a single approval.
- Never delete or overwrite a locally edited file without showing the developer what would be lost.
- Work on a clean git state: if the repo has uncommitted changes to harness files, ask the developer to commit or stash first, so the update is a reviewable diff.
- Clean up the temporary kit clone when done.

## Procedure

### 1. Read the local manifest

Read `<harness-dir>/sdd-kit-manifest.json` (look in `.claude/`, `.codex/`, `.cursor/`, `.opencode/`, `.agents/`). It records `kit_version`, the `harness` block (primary harness and directory, instruction files, additional harness directories), and, per installed file, its kit source path, hashes, and `adapted` flag. A manifest without a `harness` block is a pre-2.1.0 Claude Code install (`.claude/`, `CLAUDE.md`).

**If the manifest is missing** (install predates the manifest), enter bootstrap mode:

1. Fetch the kit (step 2) first.
2. Detect the harness directories present, then reconstruct the file list by matching installed harness files against the kit's reference layout (`<harness-dir>/agents/*`, `<harness-dir>/skills/sdd-workflow/*`, templates, scripts, vendored `<harness-dir>/reference/*`). Files in a non-Claude agent format (Codex `.toml`, adapted frontmatter) are `adapted: true`.
3. A file byte-identical to some kit version's source is verbatim; anything else is `adapted: true`.
4. Treat the installed version as unknown: apply every changelog entry's migration whose changes are not already present (verify, don't assume), and flag uncertainty to the developer instead of guessing.

### 2. Fetch the kit

```bash
git clone {{KIT_REPO_URL}} <tmp-dir>
```

Clone the whole history: step 5 compares the new files with the installed version, which is the tag `v<kit_version>` (`git -C <tmp-dir> show v3.2.0:<kit path>`). If an older version of this skill already made a clone with `--depth 1`, complete it with `git -C <tmp-dir> fetch --unshallow --tags`.

If the developer keeps a local checkout, use that path instead (read-only). Read the kit's `VERSION` and `CHANGELOG.md`.

### 3. Compare versions

- Installed `kit_version` == kit `VERSION`: report "already up to date", offer the instruction audit if it is due (§ Instruction audit), and stop.
- Otherwise, read every `CHANGELOG.md` entry newer than the installed version — these define both what changed and the migration steps.

### 4. Refresh verbatim assets

For each manifest record with `adapted: false` whose kit source changed:

- If the installed file's current SHA-256 still equals the manifest's `installed_sha256`: overwrite with the new kit version (mechanical; batch these under one approval).
- If not, the developer edited it locally: show the three-way situation (manifest version → local edits → new kit version) and ask.

**Protected files.** Deny rules stop you from changing the files in `scripts/protected-paths.txt`, on purpose, and a shell command that gets around them is still a workaround. Put their new versions, adapted ones included, in a temp folder with the same relative paths. Show the diff, then give the developer one command to run themselves, `cp -R <staged>/. <project>/`. Continue once they have run it. If the list itself changes, stage the matching deny rules and `CODEOWNERS` lines with it. A project coming from 3.x has no such list yet, so this doesn't apply to it.

**When the update crosses 4.0.0, don't refresh anything yet:** § 3.x → 4.0.0 gives the order for steps 4–6.

### 5. Merge adapted files

For each `adapted: true` file whose kit source changed:

1. Diff the kit source between the installed and new versions to isolate what the kit actually changed.
2. Apply only those changes to the installed file, preserving the project adaptations (commands, paths, policies recorded in `decisions/answers.md`) and the harness packaging (agent frontmatter or Codex TOML, `<harness-dir>` paths). Apply the same change to every copy listed for additional harnesses.
3. Show the resulting diff and get approval per file (related files may be grouped).

In `review-checklist.md`, always keep the project's worst failure and its "Also look for" lines.

### 6. Run migrations

Execute the changelog **Migration** steps for each version being crossed, in order, each with approval. Never run a destructive step (deleting files, `git rm`) without showing exactly what it removes.

#### 2.x → 3.0.0

The `CHANGELOG.md` entry stays authoritative; these are the steps it implies. Each step needs approval; apply every harness-directory step to each directory in the manifest's `harness` block.

1. **Renderer swap.** Show and remove `scripts/render-spec.mjs` and/or `scripts/render_spec.py` (and their manifest records). Install `scripts/render-spec.sh` and `scripts/render-spec.ps1` verbatim. Drop any renderer-runtime answer from `decisions/answers.md` (note it as superseded rather than deleting history).
2. **Spec assets and workflow.** Refresh `<harness-dir>/skills/sdd-workflow/templates/` (`spec-shell.html.template`, `spec.css`, `spec.js` and the trimmed `*.md.template` files), the `sdd-workflow` skill files and the agents from the kit (step 4 rules apply if they were edited locally). Existing specs keep rendering unchanged; they are not rewritten to the new templates.
3. **Stale rendered pages.** List the per-document `.html` files under `specs/` (one per markdown doc, from the 2.x renderer), delete them after approval, then re-render each spec folder with `sh scripts/render-spec.sh specs/<feature-slug>/` so each spec has a single `spec.html`. If the project commits rendered HTML (`decisions/answers.md`), tell the developer the deletions and new pages need committing; do not commit them yourself.
4. **Gitignore.** Add `specs/**/feedback.md` next to the existing SDD rendered-artifact entries in `.gitignore`.
5. **Session skills.** Install `skills/bro/SKILL.md` → `<harness-dir>/skills/bro/SKILL.md` and `skills/closing/SKILL.md` → `<harness-dir>/skills/closing/SKILL.md` (new verbatim records in the manifest).
6. **`AGENTS.md`.** In the spec-storage section, replace the old render command with `sh scripts/render-spec.sh specs/<feature-slug>/` (one page `specs/<feature-slug>/spec.html`) and add the one-line `feedback.md` flow; add the "Session skills" section (`bro`, `closing`) from the kit template. Merge as an adapted file (step 5 rules).
7. **Validate.** In step 7 below, the structure validator now also requires `scripts/render-spec.sh` and the `bro` and `closing` skills.

#### 3.0.0 → 3.1.0

No mandatory step. If `autonomy-policy.md` is vendored under `<harness-dir>/reference/`, refresh it. Install the `goblin-mode` pack only if the developer asks for it (`CHANGELOG.md` 3.1.0 Migration step 2).

#### 3.1.0 → 3.2.0

Refresh the `closing` skill in every harness directory, the vendored `memory-policy.md` and, if installed, `goblin-mode`; update the `closing` line in `AGENTS.md` (`CHANGELOG.md` 3.2.0 Migration).

#### 3.x → 4.0.0

Approval moves from a field in `tasks.json` to a record that only the developer writes, `specs/<slug>/approval.json`, and `scripts/check.sh` enforces it. The refreshed hooks look only at that record, so a task approved under 3.x stops until the developer approves it again. **Say this before you start**, and list the tasks it affects.

Do the steps in this order: scripts before the validator that requires them, hooks after the specs are ready, deny rules at the end, because they take effect at once. "The kit" is the clone from step 2; read the section of its `instructions.md` that a step names.

1. **Prepare.** Check that bash, git and `jq` are available (Git Bash or WSL on Windows); without them, stop. If `scripts/approve.sh`, `check.sh` or `sdd-bar.sh` already exist and aren't the kit's, ask the developer to rename theirs. Work on a new branch, such as `chore/sdd-4.0.0`.
2. **Ask everything at once,** each with a best guess from the repository, using the kit's `questions.md`:
   - §7: the acceptance-test root, the command that runs those tests by path, and the project's worst failure;
   - §9: the Stop hook and approval by word;
   - §11: extra protected files, secret files, commands that publish, deploy or delete data, code host and owners, the CI check, high-risk paths, and whether one person works alone;
   - §22.4–22.7: cloud sessions, permission mode, sandbox, who reviews and merges.

   Record the answers in `decisions/answers.md`, under the headings of the kit's `decisions/answers.template.md`.
3. **Scripts.** Copy `approve.sh`, `check.sh` and `sdd-bar.sh` verbatim, keeping the executable bit. Create `run-acceptance.sh` from its template. In `run-tests.sh` and `run-lint.sh`, keep the project's command and take over the kit's missing-tool guard, which fails in CI instead of skipping. The test command must leave the acceptance-test root out. Then refresh `init.sh` and the validators; run them only at the end, because they require files from later steps. Add `specs/.gitkeep`.
4. **Skills, roles and templates.** Refresh `sdd-workflow` with its templates, the other installed skills and packs, the roles and the vendored policies (steps 4 and 5 rules). Check these by hand:
   - `leader` and `reviewer` have no tool that edits files, and `leader` has no shell, in each harness's format (`instructions.md` § Subagents; Codex can only instruct them);
   - `review-checklist.md` has the worst failure filled in, and keeps the project's own lines;
   - the commit template has `Unit: <task id>` instead of `Task:`.
5. **`AGENTS.md`.** The new template is much shorter. Propose it as a merge and show a table of every current line that would go, with where it lives now: a skill, a list, `hooks/README.md`, or nowhere. Project facts, commands and conventions stay. Text about hooks, MCPs or protected areas that is still a rule becomes one line in the rules list, with its reason. Drop nothing the developer didn't approve. The rules about `approval.json`, exit 3 and the `Unit:` line are required.
6. **Specs of unfinished tasks.** Skip `done` and `rejected` tasks completely: `check.sh` doesn't ask them for a record. For every other SDD task that has a spec folder, change only the format, not what the spec says, and show the diff:
   - remove `status` and `human_approval` from the frontmatter;
   - `design.md` § Files to change: a table whose first column has each path in backticks; § Documentation targets: one path in backticks per line, or `None`. These become the approved scope, so make them complete;
   - `acceptance-tests.md` exists, names every `REQ-…` (a test, or why it is deferred), and has § Executable tests with the test paths in backticks, or `None`. If tests can be written for a task that hasn't started, propose them.

   Check that each spec can be read: `bash -c '. scripts/sdd-bar.sh && sdd_scope specs/<slug>/design.md && sdd_bar_hashes <slug>'`. Leave the task's status as it is. Remove the old `approval` and `scope` fields from these tasks in `tasks.json`; in `done` tasks they stay as history. Nothing reads them any more.
7. **Protected paths, CODEOWNERS, CI, cloud.** Follow `instructions.md` § Protected paths and deny rules (not the deny rules yet), § CI check and § Cloud instructions.
8. **Hooks.** Refresh the installed hook scripts and their wiring from `hooks/settings-snippets.md` (Claude Code now uses `"command": "bash"` with `args`; Codex commands start from the git root, and the developer must trust the changed hooks in `/hooks`; the OpenCode plugin is new). Add `on-stop.sh` and the approval hook if the developer chose them. If `run-tests-after-edit.sh` was wired, offer to remove it: the Stop hook replaces it. Install no hook the developer didn't choose. Update `hooks/README.md`.
9. **Deny rules,** in one edit per harness file, added to the rules that are already there. After this, you can't change protected files any more.
10. **Manifest, then commit** (step 7 below), if the project's git policy lets you. Otherwise ask the developer to commit. Until it is committed, a local check counts the update as work of the active tasks: it reports a missing approval, or, once a task is approved, files outside its scope.
11. **Prove it** with the kit's smoke test, `bash <kit>/scripts/smoke-test.sh <project>`, before you delete the clone. Its first check fails with exit 3 while a task still waits for the new approval; every other line must be `ok`, or `skip` for a hook the developer declined.
12. **Hand over the approvals.** End with one line per task that was `human_approved`, `in_progress` or `review`, or `blocked` after its approval: its slug, its scope, and "To approve: type `approve <slug>` here, or run `scripts/approve.sh <slug>` in a terminal" (only the command where the approval hook isn't installed). The developer reads the spec and approves; you wait. When they are done, `scripts/check.sh record --base <default branch>` must exit 0.

    Also say that the update has to be merged into the default branch before any task branch is. A task branch that still carries the update fails the check against the default branch, because every updated kit file is outside the task's scope. Approving a task also lets work on it start, so the approvals come after the commit in step 10.

Also give the developer what the installer's final summary would (`instructions.md` Phase 6): the branch-protection checklist, the permission settings to turn on, where to paste the cloud instructions, and that sessions must start at the repository root.

### 7. Rewrite the manifest and report

- Rewrite `<harness-dir>/sdd-kit-manifest.json`: new `kit_version`, `updated_at`, the `harness` block, fresh hashes for every touched file; add records for newly installed files.
- Run `scripts/validate-sdd-structure.sh` (or `.ps1`) if present, with `SDD_HARNESS_DIR=<harness-dir>` when it is not `.claude`.
- From 4.0.0 on, run `scripts/check.sh record --base <default branch>` and the kit's `bash <kit>/scripts/smoke-test.sh <project>`, and report any line that isn't `ok`.
- Delete the temporary clone and any staged files.
- Report: previous → new version, files refreshed mechanically, files merged, files skipped (locally edited, developer declined), migration steps run, and anything left for the developer.
- If the instruction audit is due, offer it as a separate step. Don't mix its edits into the update's diff.

## Instruction audit

Instructions written for one model can be dead weight, or harmful, for the next. The audit rereads them and **proposes edits only**: nothing changes until the developer approves it.

**Due** when the model differs from `instruction_audit.model` in the manifest, or when that field is missing. Use the model name the harness reports; if it reports none, ask. If the team uses several models, a line goes only when none of them needs it.

1. **Read** `AGENTS.md`, the `CLAUDE.md` stub, any other instruction or rule files the harnesses load, and the installed skills and role files.
2. **Flag** each line that is:
   - something the agent can learn from the code, such as a folder tree (link the project map instead);
   - a step-by-step procedure in `AGENTS.md` (it belongs in a skill);
   - advice to think hard or be thorough (use the harness's effort setting);
   - emphasis in capitals, such as IMPORTANT, MUST or NEVER;
   - a fix for a mistake that models no longer make. Look for why it was added (`git log -S`, `decisions/`), and say so when you find no reason;
   - something a hook, a linter or `scripts/check.sh` already enforces;
   - advice for maintainers, not for the agent;
   - a duplicate, a contradiction, or a command or path that no longer exists;
   - a hard rule without its reason. Find the reason or ask for it; don't invent one.
3. **Keep** the rules on approval, protected paths, secrets, git and stopping when blocked, even when a tool enforces them: not every session runs the tool. Only their wording may change.
4. **Propose** a numbered list, `AGENTS.md` first: the file and line, the current text, the new text or "remove", and the reason in one line. Mark guesses about what the model still needs as guesses. Then ask which numbers to apply; no answer means none.
5. **Apply** only the approved ones:
   - `AGENTS.md`, other project-owned files, and skills or roles the project adapted: edit them. In a role or skill copied to several harness directories, edit every copy.
   - Files the kit owns (`adapted: false` in the manifest): don't edit them, because the next update would then stop on a local edit. List the finding as feedback for the kit.
   - Paths in `scripts/protected-paths.txt`: give the developer the exact text to change.
6. **Record** the audit in the manifest, even when nothing changed: set `instruction_audit` to the date and the model, and refresh `installed_sha256` for the files you edited. Keep `kit_version` as it is. If the developer didn't review the list, record nothing.

Suggest watching the next few tasks: if a mistake comes back after a line was removed, restore the line, or better, turn it into a check.
