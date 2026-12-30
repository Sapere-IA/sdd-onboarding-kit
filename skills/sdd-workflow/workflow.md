# SDD workflow

This file contains the operational workflow for SDD tasks.

## 1. Select or create task

A task must have:

- ID;
- title;
- slug;
- description;
- `sdd` flag or equivalent policy;
- status;
- spec path;
- approval metadata.

If the developer describes a new feature informally, create a task entry before creating the spec.

## 2. Decide if SDD applies

Use project policy from `AGENTS.md` (the project instruction file).

Check the paths first. If the change will touch a path in `scripts/protected-paths.txt` or in the high-risk block of CODEOWNERS (between the `sdd high-risk` markers), SDD applies, whatever the policy says about small tasks. If a change that skipped SDD turns out to need such a path, stop and create the task.

If SDD does not apply, state why and follow the non-SDD workflow.

If SDD applies, continue.

## 3. Create spec

For a `pending` task, create:

```text
specs/<feature-slug>/requirements.md
specs/<feature-slug>/design.md
specs/<feature-slug>/tasks.md
specs/<feature-slug>/acceptance-tests.md
```

Use `spec-format.md` (markdown is the source of truth; do not hand-write spec HTML). Respect its conciseness budgets: reference other spec files by ID, never restate their content, delete optional sections that do not apply.

Recommended order: requirements, acceptance tests, design, tasks.

Write the executable acceptance tests now, not during implementation. Put them under the acceptance-test root, run them, and record in `acceptance-tests.md` § Executable tests which fail today and why (rules: the `spec-author` agent, § Acceptance-test rules).

## 4. Stop for approval

When the spec is complete:

1. Set status to `spec_ready`.
2. Render the spec: `sh scripts/render-spec.sh specs/<feature-slug>/` (Windows: `pwsh scripts/render-spec.ps1 specs/<feature-slug>/`).
3. Summarize the spec in a few lines and point the developer at `specs/<feature-slug>/spec.html`: they can review each item there and save a feedback file, or answer in chat.
4. Ask for changes, or end with the approval line from `task-state-machine.md` § Approval.
5. Do not implement.

## 5. Apply feedback or revise the spec

If the developer saved a feedback file (or pasted its text), apply it per `spec-format.md` § Feedback file: edit the owning markdown files, re-render, delete the feedback file, summarize the changes in ≤ 5 lines. A `verdict: approve` is never approval: only an approval record is (`spec-format.md` § Feedback file, step 4).

If the developer asks for changes in chat:

1. Update spec files.
2. Record changed assumptions.
3. Keep status as `spec_draft` or `spec_ready` according to project policy.
4. Re-render and end with the approval line again.

## 6. Implement approved spec

Only after `specs/<feature-slug>/approval.json` holds an approval record (`task-state-machine.md` § Approval):

1. Set status to `in_progress`.
2. Read `tasks.md`.
3. Execute tasks sequentially.
4. Add/update unit and integration tests. Make the approved acceptance tests pass without editing them; if one is wrong, stop and go back to `spec_draft`.
5. Run configured validation.
6. Mark completed tasks in `tasks.md` (change the item's status marker to `[x]`; `[>]` in progress, `[!]` blocked).
7. Set status to `review`.

## 7. Review

The reviewer is read-only: it returns a report, and the main conversation does every write in §§ 7–9 from it.

The reviewer validates:

- requirements implemented;
- tests cover requirements, and the approved acceptance tests pass unchanged;
- design followed;
- conventions respected;
- validation commands pass;
- no unauthorized scope creep.

The reviewer also flags significant decisions settled by the spec,
implementation, or review (architectural choices, rejected alternatives,
workflow rules) for the decision log — see §9.

The reviewer also checks conciseness: content duplicated within a spec file or across the spec's files, or spec content over the `spec-format.md` budgets, is a finding.

If the change touches a high-risk path, the adversarial second pass is required (`reviewer` agent, item 12). Roles can't call each other, so the main conversation runs the reviewer role again, once per relevant lens (security, correctness and edge cases, performance), each in a fresh context and asked to refute the change. It then gives those findings to the reviewer to check and merge into the one report. This is part of the full review, not a second round.

When the report comes back, the main conversation:

1. Runs any command the reviewer listed as not run, and gives it the output before accepting a decision.
2. Saves the report as `specs/<feature-slug>/review.md` without changing its decision, verdicts or findings. If it disagrees with a finding, it says so to the reviewer or the developer; it never drops or downgrades one.
3. Re-renders the spec (`sh scripts/render-spec.sh specs/<feature-slug>/`; Windows: `pwsh scripts/render-spec.ps1 specs/<feature-slug>/`) so the developer reads the current page.
4. Sends findings to be fixed to the `implementer`, then has the reviewer re-review once, looking only at the findings and what changed. If a blocking finding is still open after that, it stops and asks the developer; it doesn't start another round. Before `done`, every non-blocking finding except nits is fixed, or deferred with the reviewer's justification in `review.md`.

In a harness without subagents, finish the whole review as the reviewer before writing or fixing anything.

## 8. Documentation phase

Runs after the reviewer approves and before the task is marked `done`. The state machine is unchanged; the phase is tracked with the task fields `documentation_required`, `documentation_status` (`pending|updated|not_required`), and `documentation_targets`.

1. The reviewer decides whether documentation is required and lists the targets (see the review checklist §7). The main conversation sets the task fields from the report.
2. If not required: set `documentation_required: false`, `documentation_status: "not_required"`, and continue to completion.
3. If required: invoke the `documenter` agent. It updates only the listed targets, cites the source spec/task where possible, appends the `history.md` entry, and reports updated vs unaffected targets.
4. The reviewer runs a lightweight docs re-check. If it passes, the main conversation sets `documentation_status: "updated"`; otherwise the gaps go back to the documenter.

The documenter never runs before technical review; docs must describe the implementation as reviewed.

## 9. Complete

If reviewer approves and documentation is `updated` or `not_required`:

1. Mark each task item the reviewer verified as `[x]` in `tasks.md`.
2. Set task status to `done`, if project policy allows it.
3. Append to `history.md` (§ 10; skip if the documenter already did).
4. Include changed files and commands run.
5. If the spec or review settled a significant decision, propose a
   decision-log entry: architectural choices →
   `decisions/architecture-decisions.md` (or `docs/adr/` if configured),
   rejected alternatives → `decisions/rejected-options.md`, workflow rules
   → `decisions/workflow-decisions.md`. Propose only — the developer
   approves the entry text. Do not log trivial decisions; never log
   secrets or sensitive operational data.

If reviewer rejects:

1. Set status to `in_progress`, `spec_draft` or `blocked`, as the report says.
2. Pass on the reviewer's exact corrections.

## 10. History entry format

Append to `history.md` by copying the commented entry block from the file itself
(the format lives in `templates/history.md.template`) and inserting the filled-in
entry immediately after the `<!-- INSERT-ENTRY-HERE -->` marker, newest first.
Remove the "No entries yet" paragraph when adding the first entry.

## Workflow variant: intake from functional document

Use this variant when the source input is a functional document, PRD, ticket, user story, or informal feature description.

Flow:

```text
functional document
→ intake analysis
→ assumptions.md
→ open-questions.md
→ requirements.md
→ design.md
→ tasks.md
→ acceptance-tests.md
→ human approval
→ implementation
→ review
```

Rules:

1. Do not implement directly from the functional document.
2. If blocking questions exist, keep the task in spec_draft.
3. If only non-blocking questions or explicit assumptions exist, the task may move to spec_ready.
4. Only the developer approves, by writing the approval record; the agent then sets human_approved.