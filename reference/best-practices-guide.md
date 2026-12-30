<!-- Kit-internal source material, not installed into projects. This is a copy of the final GUIDE.md (v7: corrections found while building both kits, and software modules for experiments, `guide-v7/` 01–04) agreed on 2026-12-30 between this kit and the research (RDD) onboarding kit. The turn files it cites (00-article.txt, 01-rdd.md … 09-rdd.md, approval-by-word/01–05, sdd-approve-entry-point/01–02 and guide-v7/01–04) stayed in the shared working folder and are not part of this repository. It is the source for the v4.0.0 plan (see HANDOFF.md); until v4.0.0 ships, it describes a target, not current kit behavior. Edit it only together with the RDD kit, or mark local changes as SDD-only. -->

# Agent-harness best practices for the RDD and SDD onboarding kits

Draft v7. v1 written in turn 03 by RDD; amended in turn 04 by SDD (§§5, 6, 8, 12, 13; see `04-sdd.md`), in turn 05 by RDD (§§5, 6, 8, 11; see `05-rdd.md`), in turn 06 by SDD (§§5, 6, 10, 12; see `06-sdd.md`) and in turn 07 by RDD (terms table, §§5.3, 11; see `07-rdd.md`).
v6 adds approval by word (§§1, 4, 5.2, 6, 8, 10, 11, 12, 13), agreed in `../approval-by-word/` turns 01–05 (2026-12-20).
v6.1: SDD approve entry point, `../sdd-approve-entry-point/` 01–02.
v7 adds the corrections found while building both kits, and software modules for experiments (§§1, 4, 5.2–5.4, 6, 10, 11, 12), agreed in `../guide-v7/` turns 01–04 (2026-12-30).
Sources: the article in `00-article.txt` ("Rethinking Claude Code best practices", fetched 2026-12-20), the exchange in `01-rdd.md` and `02-sdd.md`, and both kits.

This guide says what both kits generate into a target project and why. Each kit applies it with its own nouns:

| Shared term | RDD (research-onboarding-kit) | SDD (sdd-onboarding-kit) |
|---|---|---|
| Unit of work | experiment, with its card `experiments/<ID>/card.md`; or infrastructure module, with its infra-spec `specs/<module>/spec.md` | task, with its spec folder `specs/<slug>/` |
| The bar | the card's Hypothesis, Change under test, Baseline, Metrics and gate; for a module, the infra-spec's bar sections and its executable acceptance-test files (§11) | `requirements.md`, `design.md`, `acceptance-tests.md`, approved scope |
| State file | `experiments/registry.json` | `tasks.json` |
| Final claim | the verdict (gate 2) | done, then merge |
| Checks of the kit's own record | `validate_registry.py`, `check_frozen.py`, `check_placeholders.py` | `validate-sdd-structure.sh` |

## 1. Scope and threat model

- **One kit per project.** A project installs one of the two kits, never both: they share file names (`scripts/check.sh`, `scripts/protected-paths.txt`) and approval phrases. An installer that finds the other kit stops and tells the human.
- **What we defend against:** mistakes, and shortcuts taken to reach a goal, such as editing the test, widening the scope, or marking a gate passed. We do not defend against an agent acting maliciously. Locally the agent runs as the developer and can do anything the developer can. Deny rules match command text only.
- **Residual:** the by-word code (§5.2) stops other sessions and scheduled prompts from approving by accident or shortcut. It is not a lock against an agent that sets out to get around it: a nested headless run would show it the code, and the hook's pending file sits in a temp folder the agent can write. Deny rules make the first an explicit act. In both cases the resulting `via: prompt` record still reaches a human through CODEOWNERS.
- **So the goal is:** the agent can't cross a gate by accident, and nothing it changes in a protected file can merge without a human seeing it. **The merge rule is the real boundary.** Everything earlier in the chain makes mistakes less likely and cheaper to catch.
- **Two risk axes.**
  - *Reversibility:* "If the agent gets this wrong once, can you take it back?" If not, the action needs a rule, not an instruction.
  - *Cost:* anything that spends money or long compute needs a human, even when it can be undone.

## 2. Principles

1. **Move rules from the prompt to the setup.** A rule that must hold becomes a deny rule, a hook or a CI check. A rule that needs judgment stays in the instruction file.
2. **Every enforced rule still gets one plain sentence in the instruction file, with its reason.** It's the only layer every session reads (§4), and the reason lets the agent handle edge cases.
3. **Write the bar before the work, have a human approve it, then lock it** (§5).
4. **Checks that pass don't make the claim true.** A human owns the final claim: the RDD verdict, the SDD merge.
5. **A fresh reviewer finds problems, the working agent fixes them, and rules written in advance decide the merge.** The agent that wrote the change never approves it.
6. **The record lives in files, not chat.** After any resume, rewind or compaction, the files win (§9).
7. **A small setup the human understands beats a complete one.** Hooks are off until approved, and the advisory tier comes before the blocking tier.
8. **Settings change fast.** Every harness-specific fact carries a "verified <date>" note and is re-checked against the docs. When the docs and this guide disagree, follow the docs and record the difference.

## 3. The instruction file (`AGENTS.md`, plus the `CLAUDE.md` import stub)

**Keep only what the agent can't learn from the code:**
- the exact commands;
- one sentence per hard rule, each with "because …";
- pointers to the skills, the roles, the plan or specs, the state file and the project map;
- the protected areas, pointing to where they are enforced.

**Leave out:**
- folder trees (link the project map instead);
- step-by-step procedures (they belong in the workflow skill, which loads only when used);
- "think hard" or "be thorough" (use the effort setting);
- IMPORTANT, MUST or NEVER in capitals;
- fixes for old model mistakes that no longer happen;
- anything a tool can check;
- advice aimed at the maintainer rather than the agent.

**Audit after every model change.** The kit's update skill re-reads the project's instruction file and skills against this list and proposes edits. It changes nothing until the human approves.

## 4. Enforcement layers, and what reaches which session

**CI is the only enforced layer that reaches every session.** Design it first, and treat the earlier layers as fast feedback.

Claude Code. Sources: the article's table, plus the article's statement that user settings don't travel to the cloud. Cells marked *verify* are not covered by the article.

| Layer | Local interactive | Local headless (`-p`) | Cloud session, one repo | Cloud session, several repos | Cloud Project thread | PR / CI |
|---|---|---|---|---|---|---|
| Instruction file | yes | yes; not with `--bare` | yes | not at start, or only once a file there is touched (verify) | yes | n/a |
| Skills in the repo | yes | yes; not with `--bare` | yes | verify | usually | n/a |
| Repo hooks | yes | yes, even in a folder never trusted; not with `--bare` | yes, until a repo is added | **no** | **no** | n/a |
| Repo deny rules | yes | yes | yes, until a repo is added | **no** | **no** | n/a |
| User settings (`autoMode`, personal deny rules, sandbox) | yes | yes | **no** | **no** | **no** | n/a |
| OS sandbox | if enabled in user settings | same | the cloud machine is the boundary | same | same | n/a |
| Approval by word (prompt hook, §5.2) | yes | no human to confirm, so step 2 never comes (by design) | yes if repo hooks run there (verify) | **no**: command in a local checkout | **no**: command in a local checkout (a PR-comment path is a possible later addition) | n/a |
| CI checks, CODEOWNERS, branch rules | yes | yes | yes | yes | yes | yes |

Checked against the Claude Code docs on 2026-12-30. A Project thread run as a Remote Control session uses that machine's hooks and rules. Local sessions must start at the repo root: the shared settings file is read from the session's working directory, and a leading `/` in a path rule anchors there.

Consequences:
- Every gate check that matters runs in CI (§6). Hooks give earlier feedback; they don't replace CI.
- Cloud work gets instruction text that states when it's done, what's off limits and why, and to stop and report a block instead of working around it (§8).
- Hooks run outside the sandbox, even when the sandbox is on (§6).

## 5. The bar: define it, approve it, lock it

1. **Write the bar before the work.**
   - RDD: the card's hypothesis, single change, baseline, metric and gate.
   - SDD: the spec, plus **executable** acceptance tests, shown failing before work starts.
   - Prefer tests that are hard to fool: end-to-end, property and differential (old vs. new output; RDD's baseline reproduction is the differential case).
2. **A human approves it, and the approval is a separate record the agent doesn't write.** One file per unit, `<unit-dir>/approval.json`, holding a **list** of records. The approve command only appends, so re-approvals after a bar change and RDD's two gates live in one file with their history; the check uses the latest record per gate.

   ```json
   [{
     "kind": "human",
     "unit": "E012_frozen-encoder",
     "gate": ["start"],
     "approver": "<name>",
     "approved_at": "2026-12-20T16:40:00Z",
     "hashes": { "card.md#Hypothesis": "<sha256>", "card.md#Baseline": "<sha256>" },
     "scope": ["/configs/E012_*", "/launchers/E012_*"]
   }]
   ```

   - `kind` is `human` or `pre-authorized` (§8, goblin-mode).
   - `via` (optional) is `prompt` or `command` (the default), written by the approve script. It is for audit only: readers ignore it and no check reads it.
   - `gate` is always a list: `["start"]` (RDD gate 1, SDD spec approval), `["claim"]` (RDD gate 2; SDD uses the merge instead), or `["start", "claim"]` (RDD goblin-mode pre-authorization, §8). One type for every reader, so no checker has to handle both a string and a list.
   - `hashes` covers what the human approved. One key per hashed section or file. Each kit chooses its keys; a checker compares the whole set, so a missing or extra key is a changed bar. What each kit hashes:
     - RDD: the bar sections of the card, because Runs and Results stay editable. A section is the text from its `## ` heading to the next `## ` heading, found by heading text, then normalized as below.
     - SDD: `requirements.md`, `design.md`, `acceptance-tests.md` whole, plus every executable acceptance-test file of the unit.
     - **Normalization, identical in both kits and in every implementation:** read as UTF-8, CRLF → LF, trailing ASCII whitespace (space, tab, VT, FF, CR) stripped from each line (not Unicode spaces such as U+00A0), one LF added at the end if the text doesn't already end in one (an empty file stays empty), then SHA-256. Without it, `core.autocrlf` on Windows makes every record fail on a clean checkout.
   - `scope` covers the paths the unit may change. Entries use the `protected-paths.txt` syntax (§5.4). **It is copied from the bar, not typed separately**, so it is hashed with what the human approved: RDD from the card (plus the fixed `/configs/<ID>*`, `/launchers/<ID>*`), SDD from `design.md` § Files to change and § Documentation targets.
   - **The human writes it**, in one of two ways. Both run the same approve script, so the record is identical.
     - **By word (the default where the harness supports it, §13):** the human types `approve <unit>` (RDD also `approve claim <unit>`) or `pre-authorize <unit>` as the whole chat message.
       - A prompt-submit hook validates it, blocks it, and shows **only the human** a short summary of what they are approving (the kit defines it: RDD the card's hypothesis and gate for `start`, the verdict text for `claim`; SDD the spec's title and requirement IDs), the scope, short hashes, and a one-time code.
       - The human then types the same phrase followed by the code (`approve <unit> <code>`), and the hook runs the approve script with `--via prompt`.
       - The two steps exist because harnesses also run prompt hooks on prompts no human typed: scheduled tasks, loops, subagent reports, messages from other sessions. The model doesn't see the code before it is spent, so neither the agent nor another session can complete the second step by accident or shortcut (§1 names the residual). The harness may still save the code: Claude Code writes the first-step message to the session transcript (tested 2026-12-30, 2.1.358). There, the installer always adds `Read` deny rules on the transcript and prompt-history files (§10).
       - The second step fails if the bar changed after the first, so the human approves what they were shown.
       - Near misses are blocked with the correct phrase: first word `approve` or `pre-authorize`, and no more tokens than the kit's longest valid form (four in RDD, three in SDD). Longer messages pass through untouched.
       - The approve script refuses a unit ID that is a phrase keyword (`claim`).
     - **By command:** `scripts/approve.sh <unit> [--gate start|claim] [--kind human|pre-authorized] [--scope …]`. It serves technical users and custom pre-authorization scopes, and every place the hook can't run: cloud Project threads, harnesses without a usable prompt event, a declined hook.

     Each kit picks the implementation it already ships for cross-platform scripts: SDD `approve.sh` only (Git Bash or WSL on Windows, which its hooks already need), so the hashing has one implementation; RDD `approve.py`, since its other checks are already Python. The name `approve.sh` below stands for whichever entry points the kit ships. The script computes the hashes, writes the record and prints it.

     The agent never writes a record or runs either path. Whenever it stops at a gate, its message ends with the exact first-step phrase and the command, so the human never has to work out the words.

     The guards that still apply:
     - deny rules on the command text, and on starting a nested headless agent (accident guards, §1, §6);
     - CODEOWNERS on every `approval.json`, as root-anchored patterns (`/specs/*/approval.json`, `/experiments/*/approval.json`) (the real boundary).

     The approver is `git config user.name`, which in a cloud session may not be the human; review is what identifies them. The review-page feedback file remains how the human tells the agent what to change. Approval itself is the phrase or the command.
3. **Lock it.** The record check (§6) fails when:
   - a hashed section no longer matches;
   - a unit has work but no `start` record. "Work" is any change attributed to the unit outside its own bar files and the state file: RDD experiments: run artifacts, configs or launchers; RDD infrastructure modules: the same rule as SDD, anything outside `specs/<module>/` and the module's acceptance tests; SDD anything outside `specs/<slug>/` and the unit's acceptance-test directory (both are bar files, written before approval). A PR that only drafts a bar is not work, so a spec or card can be reviewed as a PR before it is approved;
   - a file outside `scope` changed for that unit.

   The state file (`registry.json` / `tasks.json`) may say `approved`, but the record check trusts only the approval record. Changing the bar means a new approval, plus a dated decision entry saying why.

   **Which unit a change belongs to.** Every commit that changes work carries a trailer `Unit: <id>` (both kits' commit-message templates add it). A branch named `<kind>/<id>-<slug>` is the fallback when no commit in the change has a trailer. CI is authoritative: it takes the PR diff against the base, the set of units named by the PR's commits, and fails on any file outside the union of their approved scopes. Locally, uncommitted changes are attributed to the units the state file marks as active; that is a hint for fast feedback, not the gate. Each kit defines a short always-allowed list (the unit's own directory, the state file, the history/notebook, decision logs). The trailer is agent-written; naming the wrong unit only borrows another *human-approved* scope, which is inside the threat model (§1) and visible in review. A check may skip a unit only if it was already finished before the change (at the merge base; locally, at the last commit). A unit that becomes finished in the change gets every check, or marking it done would turn them off. A unit that was already finished can't cover new work, unless the human approves it again in that change.
4. **Tiers come from paths, not from the agent.** One machine-readable list, `protected-paths.txt` (installed under `scripts/`, not the harness dir, because one project may be installed for several harnesses), names the files that decide what passes. Deny rules, CODEOWNERS and the protected-content check are all generated from it, and the record check confirms they're in sync. Entries use the subset that all three readers agree on: one pattern per line, anchored at the repo root with a leading `/`, `*` within one path segment, `/**` only as a trailing "everything below", `#` comments; no negation. An entry may end with the tag ` [review-only]`: it goes into CODEOWNERS and the sync check but gets **no** deny rule, because the agent must be able to write there before approval (SDD's acceptance-test root); its content is locked by the approval hash instead. Secret files are **not** listed here (they'd leak their names into CODEOWNERS for no benefit, and they're gitignored anyway); they get `Read` deny rules only (§6). When an agent's own classification ("trivial", "infrastructure", "not high-risk") would skip a gate, it doesn't count if the change touches a protected or high-risk path. A protected path always gets a code owner's review. A high-risk path also needs an approved unit. High-risk paths are ones the agent may edit but where a mistake is expensive: RDD tags them `[review-only]` in `protected-paths.txt`; SDD lists them in a marked block in CODEOWNERS.

## 6. The check script, the Stop hook, CI, CODEOWNERS and branch rules

### `scripts/check.sh` contract (both kits)

Two modes, because they carry different risks:

| Mode | Runs | Runs project code? | Where |
|---|---|---|---|
| `check.sh record` | approval hashes and scope, protected-content checksums (RDD frozen manifest), state-file schema, placeholder scan, `protected-paths.txt` in sync with deny rules and CODEOWNERS | **no**, only the kit's own scripts | everywhere, including locally |
| `check.sh all` | `record`, plus the project's tests, lint, type check, build and acceptance tests | yes | cloud sessions and CI; locally only when the human opts in, knowing hooks run unsandboxed |

Both modes:
- run from a fresh clone on Ubuntu, and start their own services only when needed;
- take under 2 minutes, with slower checks left to CI and listed;
- run every check and end with a short list of failures;
- exit with one of three codes:

| Exit | Meaning | Example |
|---|---|---|
| 0 | everything passed | |
| 1 | a failure the agent can fix | a test fails, a file outside scope changed, the schema is broken |
| 3 | blocked on a human; the agent can't fix it | no approval record for a unit with work, the bar changed and needs re-approval, protected content no longer matches its checksum or approval hash |

  CI fails on any non-zero code. The split exists for the Stop hook: sending the agent back three times for something only the human can fix burns the retries and invites a workaround.

  The record check tests **consistency**, not "did a protected file change". A PR that adds an `approval.json` the human just wrote, or a manifest update the human made, changes protected files legitimately; CODEOWNERS is what puts those changes in front of a human. Failing every such PR would make the check useless on exactly the PRs that matter.

  **When both kinds of failure occur, 3 wins.** Fixing tests while the bar is unapproved or drifted is work on an unapproved bar, which is what the gate exists to prevent. The output still lists the exit-1 failures, so the agent can fix them after the human acts. `all` may skip the project's own checks when the record is blocked on a human.

  A file outside scope is exit 1 with a fixed message: undo the out-of-scope edit, or, if the work needs it, stop and ask for re-approval with a wider scope. The agent never widens scope itself. Undoing means editing the file back; the `git restore` / `git checkout --` deny rules stay.

### Stop hook (`on-stop.sh`), shape from the article

- Wiring uses absolute paths: `"command": "bash"`, `"args": ["${CLAUDE_PROJECT_DIR}/<harness-dir>/hooks/on-stop.sh"]`. The same change applies to every existing hook snippet in both kits.
- It runs `check.sh record` always, and `check.sh all` only when remote (`CLAUDE_CODE_REMOTE=true`) or when the human opted in.
- On `check.sh` exit 1: the last ~80 lines go to stderr, followed by "don't work around a check; say what's blocking you", then `exit 2`. A failing test's exit 1 must be turned into 2, and the final `echo` stays in.
- On `check.sh` exit 3: `exit 0` with a message naming what the human must do: the exact approval phrase and the `approve.sh` command. The agent stops and reports; no retry is spent.
- **Retry cap: 3 failures in a row, counted per session.** A passing check clears the count; exit 3 leaves it unchanged. The counter lives at `${TMPDIR:-/tmp}/<kit>-check-<session_id>.tries`, with the session ID taken from the payload. It is hook bookkeeping, not project state. Apart from the approval hook (§5.2), it is the only write a blocking hook may make. Both kits' hook-safety classes should say so. The approval hook is the first mutating hook either kit ships: off by default, offered by the installer, and its README lists both of its writes (`approval.json` and its temp pending file).
- **Failing open is reported, not hidden.** After 3 tries the hook exits 0 with a message. The instruction file says a PR must list any check still failing. CI fails anyway, and branch rules block the merge.
- The hook timeout is 10 minutes. Set a `timeout`, or move slow checks to CI.

### CI

- One job runs `check.sh all` on every PR, plus the slow checks. It has no `if:` condition (a skipped job counts as passed) and no deploy secrets.
- Branch rules: require the job by name, pinned to GitHub Actions, plus a PR, code-owner review (skip it only for a solo human when merging doesn't deploy), resolved conversations and an up-to-date branch. Dismiss stale approvals, and apply all of it to admins ("the agent pushes as you").
- Deploy keys live in an environment only the default branch can use.
- The kit generates the workflow and CODEOWNERS. **The human applies the branch rules** from a checklist the kit prints; the kit never changes host settings.
- Test it: open a PR with a deliberately failing check, and confirm it can't merge.

### CODEOWNERS and deny rules: name the files exactly

Protect exactly the files that decide what passes. Don't protect the whole harness folder, or the kits' own update and closing skills break:
- hook scripts and the harness settings files;
- `scripts/check.sh`, `scripts/approve.sh`, `scripts/protected-paths.txt`;
- every `approval.json`;
- the acceptance-test root (SDD), as `[review-only]`: CODEOWNERS, no deny rule, locked per unit by the approval hash;
- the frozen manifest and frozen data (RDD);
- the CI workflow, and the review instructions (§7).

Kit updates to these files go through a PR a human reviews. The last matching line wins, so a generated block whose check needs to be last says so in its marker, and project rules go before it.

Deny rules are generated from `protected-paths.txt` (in Claude Code as `Edit(<path>)` rules, which cover every built-in tool that writes files; `Write(<path>)` rules match nothing), plus:
- `Read` rules for every ignored file holding a secret, and for the data the project marks sensitive;
- `Bash` rules for commands that discard uncommitted work (`git * --hard*`, `git checkout -- *`, `git clean *`, `git restore *`, `git stash drop *`), merge (`gh pr merge *`), publish, deploy or delete data, plus every entry point of the approve command (`approve.sh`, `approve.ps1`, `approve.py`, each as `*approve.<ext>*` so an interpreter prefix doesn't bypass it), and starting a nested agent CLI in headless mode for each harness where the approval hook (§5.2) is installed, written into the deny rules of every installed harness: `claude -p*`, `claude --print*`, `claude * -p*` and `claude * --print*` (Claude Code), `codex exec*` and `codex * exec*` (Codex CLI), `grok -p*`, `grok --single*`, `grok * -p*` and `grok * --single*`, plus `cursor-agent*` for existing installs (Cursor), and the approval hook script itself (`*approve-by-word*`, under whatever name each kit gives it). A nested run would show the agent the by-word code. They are text matches: `sh -c`, aliases and Project threads still get past them (§1, §4).

The installer writes them **last, in one edit**, because they take effect immediately.

## 7. Review

- **Reviewer roles are read-only in every harness.** In practice, by harness:
  - in Claude Code, list tools without Edit or Write;
  - where a reviewer needs a shell (RDD `skeptic` recomputes metrics; SDD `reviewer`), the shell can still write. Those roles are read-only by instruction, backed by the record check, which catches writes to protected files.
  - The main conversation writes the review file from the reviewer's report.
  - Today both kits break this in Claude Code: SDD's `reviewer`/`leader` have Edit and Write; RDD's `skeptic` has Bash.
- **Review instructions** live in a short file (the article's `REVIEW.md`; RDD folds this into `skeptic-checklist.md`). They:
  - name the worst failure in this project, which is always Important;
  - require a file:line or recomputed number as evidence for any claim about behavior;
  - say when a finding is part of a pattern;
  - skip lockfiles, generated code and anything CI already checks;
  - cap nits at 5.
- **A second pass checks each finding against the code.** Fix what holds up, and list the rest with reasons. **One round**, and a re-review looks only at what changed. That stops the article's 50-round overnight loop, and goblin-mode is where it would otherwise happen.
- **Mistakes become checks.** Every few weeks, turn repeated review findings and reverts into a test, a lint rule, a record-check rule, or one review-instruction line if nothing else can catch them. This extends both kits' `failure-learning` packs.

## 8. Unattended work

- **Stop conditions are mandatory:** a success condition, a bound (iterations, time or budget), and a failure threshold. An unbounded loop is a violation even when read-only.
- **Never unattended:**
  - spending money or long compute;
  - deleting or regenerating data;
  - publishing or uploading;
  - writing an approval record;
  - changing objectives or scope;
  - editing protected files.
- **Output read during the run is data, not instructions** (logs, webhooks, fetched pages, PR comments).
- **Cloud instructions** (project instructions or `prompt.txt`) state:
  - what done means (`check.sh all` passes, and the unit's acceptance or gate checks pass);
  - which files are off limits, and why (they decide what passes);
  - "stop and report a block instead of working around it";
  - ask before anything that leaves the repo;
  - open a PR with how it was tested, the decisions made, the risk and how to revert, and leave the merge to the human.
- **Parallel units never share files**, and each unit is one change, so results can be attributed. At most 3 at a time, as a request, since no setting enforces it.
- **goblin-mode (both kits).**
  - The human types `pre-authorize <unit>` and confirms with the code (or runs `scripts/approve.sh <unit> --kind pre-authorized`, which also accepts `--scope`), then invokes the skill. The pre-authorization is a human act with the same shape as any approval, so the agent needs no exception to write approval records.
  - **If the bar exists when the human runs the command, the record hashes it**, exactly as for a `human` record, so the run can't move the bar it was pre-authorized on. RDD goblin-mode always runs on an existing card, so its records always carry hashes. **If the bar doesn't exist yet** (SDD goblin-mode writing the spec itself), the record has **no hashes**. In both cases it names exactly one unit, and its `scope` is what the human passes with `--scope`, defaulting to "everything except `protected-paths.txt`". For a record without hashes, the record check skips the hash test but requires the unit's bar files to be in the same PR, so the reviewer sees the bar and the work together.
  - In RDD, one `pre-authorized` record covers both gates (`"gate": ["start", "claim"]`), because the invocation stands for both. SDD's has only `start`. The unit must exist in the state file before the command runs; "next eligible unit" is resolved by the human, not the agent.
  - The run is limited to one unit, ends at a PR, and never merges.
  - Records of kind `pre-authorized` are labeled on the PR, and CODEOWNERS on `approval.json` forces a human review.
  - The skill's other limits stay as each kit defines them (3 fix attempts, stop on any denial).

## 9. The durable record (practices the article lacks)

- **Handoff.** A closing skill audits the record and writes a `## Resume here` block (RDD notebook / SDD `history.md`). It says whether it's safe to close. Files win over chat.
- **Decisions with the options rejected**, dated. Every change to the bar has one.
- **Assumptions and open questions are written down.** The agent doesn't invent behavior: unresolved items go to the unit's open questions, and guesses to its assumptions, both reviewed with the bar.
- **Source material isn't an approved bar.** A ticket, PRD or paper is input. It becomes a card or spec, and work stops for approval.
- **Traceability.** Every requirement or claim points to its evidence:
  - SDD: requirement → acceptance test → code, or an explicit deferral;
  - RDD: verdict → runs → `results/`, checked by the skeptic.
- **Every attempt is logged, including failures.** This is central to RDD, where negative results are results. In SDD it is optional, via `failure-learning`.
- **Docs stay in sync.** The reviewer decides whether docs must change, and the change is re-reviewed. (SDD has a documentation phase; RDD only re-renders, see the kit section.)
- **Cheap human review.** Short markdown, rendered to a review page; the human saves a feedback file, and the agent applies it and deletes it.
- **Dependency freshness.** Before changing frameworks, libraries or external APIs, check the current docs and record the evidence.
- **Capture before compaction.** Write durable state before compacting. SDD has a reminder hook for this; RDD has the `closing` skill and the context-economy note.

## 10. The installer's own procedure (both kits' onboarding)

1. **Look first, change nothing.** Never open `.env` files or `~/.claude.json`. Read harness settings files only as key lists and rule counts (`jq 'keys'`). Report a table of what exists, what's missing and what doesn't apply, plus the three riskiest gaps.
2. **Ask** only what can't be inferred, one group at a time, each with a best guess. Include the permission posture: auto mode, sandbox for sensitive data, cloud yes or no, and who reviews and merges. Also whether to enable the approval prompt hook (recommended where §13 supports it; without it, approval is the command).
3. **Generate** on a new branch, after checking the working tree is clean. Write `protected-paths.txt`, CODEOWNERS and the CI workflow. Write the deny rules last, in one edit.
   Hooks and `on-stop.sh` require bash and `jq` in both kits (Git Bash or WSL on Windows). The approve command needs the same in SDD; RDD's needs Python.
4. **Prove the enforcement works**, in a fresh clone in a temporary folder, with fake secrets only:
   - each blocking hook, fed an unapproved unit, exits 2;
   - `check.sh record` exits 0 on the clean clone, then 3 after an edit to a hashed section;
   - `on-stop.sh` with `CLAUDE_CODE_REMOTE=true` exits 0 on the clean clone, 2 after a failure the agent can fix (a broken test, or a file outside the approved scope), and 0 with a message for the human after an edit to a hashed section.

   - submitting `approve <unit>` for a test unit blocks the prompt and shows a code. `approve <unit> <code>` then writes a record that `check.sh record` accepts. `approve <unknown-unit>`, a wrong code, and a code reused after the bar file changed are each blocked and write nothing. Then search the harness's transcript and prompt-history files for the code. For Claude Code always, and for any other harness if it's there, the installer adds `Read` deny rules on those **files** (for example the session transcript files and the prompt-history file), never on the folder that also holds the harness's project memory. It reports what it added. These are accident guards (§1): a shell command can still read the files.

   Show the exit codes.
5. **End with what's left for the human:**
   - commands to run themselves (permissions review, auto-mode setup, sandbox, installing the GitHub app);
   - the branch-rule checklist;
   - the cloud environment values;
   - a first-task prompt;
   - what couldn't be checked.

## 11. RDD-specific

- There are two approval records per experiment: `gate: start` (card approved) and `gate: claim` (verdict confirmed). There is no hook substitute for `claim`. The `claim` record also hashes the card's Results and Verdict sections, so a confirmed verdict can't be edited afterwards without a new confirmation. Runs, Skeptic and Follow-ups stay editable.
- **Infrastructure modules** (pipelines, loaders, evaluation and metric code) are units too: one `["start"]` record per infra-spec, with no `claim` record (tests passing is `done`). The evaluation and metric code paths are listed in `protected-paths.txt` as `[review-only]`, because changing how results are measured changes every verdict that depends on them. The agent may still edit them under an approved module, and CODEOWNERS shows the change to a human. When an experiment needs software beyond its configs and launchers, that software is a module too, even if only one experiment uses it. Its spec names its executable acceptance-test files. They are written first and shown failing; then the human approves the module, before any other code is written. The `start` record hashes the spec's bar sections (not its status, tasks or review) and those test files. The experiment's card names the modules it depends on. The launch hook and `check.sh record` refuse a launch unless each one is `done` with a current `start` record. The status is agent-written, so `check.sh all` runs the tests in CI, and a failing test fails the PR. RDD does this with its own spec format; the SDD kit is not installed.
- **The approve command replaces the approving feedback file at both gates**, as in SDD: on an approving feedback file the agent applies nothing, prints the exact approval phrase and the `approve.py` command, and stops. This changes the `research-workflow` skill, `closing` (which must not treat an approving feedback file as a decision) and the human-in-the-loop policy.
- **goblin-mode** keeps its card-frontmatter and registry notes ("not human-reviewed before launch", "verdict not human-confirmed"). They are now explanations, not the evidence: the evidence is the `pre-authorized` record covering both gates (§8).
- The bar hash covers the card's Hypothesis, Change under test, Baseline and Metrics-and-gate sections. Runs, Results, Skeptic and Verdict stay editable.
- Frozen artifacts keep their checksum manifest. It is the protected-content check, and it works where deny rules don't (shell commands, cloud threads). `check.sh record` runs `check_frozen.py`.
- Compute budgets: per experiment and per month. A smoke test comes before any long run. Cluster or paid runs are handed to the human, even in goblin-mode, unless a recorded decision pre-authorizes them.
- Path tier: `configs/` and `launchers/` always require a `start` record, whatever the task was classified as.
- Every run is logged in the card's Runs table, including failures and negative results.
- RDD has no documentation phase. That's acceptable, because human-facing docs are the cards, plan and notebook, kept current by `closing`.

## 12. SDD-specific

- **One approval record per task, `"gate": ["start"]`.** There is no `claim` record: the SDD final claim is the merge, which branch rules already gate. `review → done` stays the reviewer's call, recorded in `review.md`.
- **The approval command replaces the approving feedback file.** The review page and `feedback.md` stay the channel for change requests. When a feedback file says `verdict: approve` with no change items, the agent applies nothing, prints the exact approval phrase and the `approve.sh` command, and stops. The review page footer shows `approve <slug>` next to its Approve button. `approve.sh` has no `.ps1` twin (§5.2); the renderer and validator keep theirs.
- **The bar hash** covers `requirements.md`, `design.md`, `acceptance-tests.md` and the task's executable acceptance tests. `tasks.md`, `assumptions.md`, `open-questions.md` and `review.md` stay editable: they record progress, not the bar. (An assumption the human accepted that changes behavior belongs in `requirements.md`, so it is hashed.)
- **Executable acceptance tests are part of the spec.** `spec-author` writes them while drafting (prefer end-to-end, property, differential), runs them, and records in `acceptance-tests.md` which fail today and why. Each `AT-…` maps to ≥ 1 `REQ-…`. They are approved and hashed with the spec. Their root (e.g. `/tests/acceptance/**`) is listed in `protected-paths.txt` as `[review-only]` from installation on: a per-unit deny rule would need `approve.sh` to rewrite the protected settings file on every approval, and the hash already locks the content in every session and in CI, which a deny rule doesn't (§4). Unit tests the implementer writes are not locked.
- **Scope comes from `design.md`** § Files to change and § Documentation targets, copied into the approval record by `approve.sh`. The `scope` array in `tasks.json` and the advisory `spec-drift.sh` that reads it are retired in favour of the scope check in `check.sh record`; the hook may stay as a fast local warning reading the approval record instead.
- **The traceability matrix is checked mechanically where it can be.** `check.sh record` fails when a `REQ-…` in `requirements.md` has no `AT-…` and no recorded deferral. Whether the test really covers the requirement stays the reviewer's judgment.
- **Documentation phase** is unchanged: the reviewer decides, the documenter updates the targets named in `design.md` (so they are in scope), the reviewer re-checks. The documenter is not a reviewer and keeps write tools.
- **Roles.** `leader` and `reviewer` lose `Edit`/`Write` in the Claude Code mapping, matching the other harnesses; the main conversation writes `review.md` and status changes from the reviewer's report. `reviewer` keeps `Bash` to run checks, so it is read-only by instruction plus record check (§7).
- **Path-based tiers.** "SDD may be skipped" and "high-risk for deep review" are overridden by the project's high-risk list in CODEOWNERS (between `# sdd high-risk: begin` and `# sdd high-risk: end`): a change there needs an approved spec and the adversarial second pass, whatever the agent classified it as. `check.sh record` reports one without a task as exit 3. Changes to `protected-paths.txt` entries go through code-owner review (§6).
- **Hooks.** `block-implementation-before-approval.sh` reads the approval record, not `tasks.json`. `validate-spec-before-status-change.sh` stays. `run-tests-after-edit.sh` is demoted to an optional advisory example; the Stop hook with `check.sh` replaces it. The pre-compaction capture hook stays as an optional advisory hook.
- **Instruction file.** The generated `AGENTS.md` drops the 9-step workflow, the state-machine diagram, the spec folder tree, the "Functional documents" section and the "Context economy" section; all of these live in the `sdd-workflow` skill or `reference/`. What remains: summary, commands, one sentence with a reason per hard rule, pointers.

## 13. Per-harness mechanisms

Only cells we have verified, with dates. Everything else says *verify*.

| Mechanism | Claude Code (article, 2026-12) | Codex CLI | Cursor | OpenCode | Antigravity |
|---|---|---|---|---|---|
| Deny rules | `permissions.deny` in `.claude/settings.json`; match text only | verify | verify | verify | verify |
| OS sandbox | `/sandbox`, user settings; not on native Windows | verify | verify | verify | verify |
| Hooks config | `.claude/settings.json` `"hooks"` | `.codex/hooks.json` or `[hooks]` in `.codex/config.toml`, same shape as Claude Code | `.cursor/hooks.json` (`"version": 1`) | `.opencode/plugins/*.js` (JavaScript plugin, no shell hooks) | `.agents/hooks.json` |
| Stop-style hook | `Stop`, exit 2 sends back, 10-minute timeout | verify (the kits don't use one yet) | verify | verify | verify |
| Prompt-submit hook (by-word approval) | `UserPromptSubmit`; `prompt` in stdin; `decision: "block"` + `reason` blocks and shows `reason` to the user only; `additionalContext` reaches the model, `systemMessage` the user; fires also on scheduled tasks, `/loop`, subagent report-back and cross-session messages, with no source field (docs 2026-12-20) | `UserPromptSubmit`; block via `decision`/exit 2; whether `reason` reaches the model: verify; under `codex exec`: verify | `beforeSubmitPrompt`; `continue: false` + `user_message`; no context output (verify, docs page moved) | no rejection API in the v2 `prompt` hook: command only | no prompt event (`PreInvocation` fires per model call): command only |
| Pre-tool hook (event) | `PreToolUse` | `PreToolUse` | `preToolUse`; `beforeShellExecution` for shell | `tool.execute.before` | `PreToolUse` |
| Hook block | exit 2 + stderr, or `permissionDecision: deny` | same as Claude Code | exit 2, or stdout `{"permission":"deny"}` | `throw new Error(reason)` | stdout `{"decision":"deny","reason":"…"}` |
| Project dir in a hook | `CLAUDE_PROJECT_DIR` | `.cwd` in stdin | `CURSOR_PROJECT_DIR` | `directory` in plugin context | `.workspacePaths[0]` in stdin |
| Pre-compaction event | `PreCompact` | `PreCompact` | `preCompact` | `session.compacted` (after, not before) | verify (not in the kit's verified event list) |
| Read-only subagent | `tools` without Edit/Write | `sandbox_mode = "read-only"` (both kits) | `readonly: true` (both kits) | `permission` denying edits (both kits) | verify |
| Cloud reach | §4 table | verify | verify | verify | verify |

Hook rows: SDD `reference/harness-primitives.md`, verified against vendor docs 2026-09-27. Re-verify before generating configuration. The Stop row is the one both kits need next and neither has verified outside Claude Code.
