# SDD review checklist

The reviewer must validate the implementation against the approved spec.

## How to review

**Worst failure in this project:** {{WORST_FAILURE}} Look for it first. A finding that could cause it is always blocking.

**Also look for** (mistakes that came back and no test, lint rule or record check can catch; at most 5 lines): none yet.

- **Evidence.** Every claim about behavior, in a finding or a verdict, cites `file:line` or a command and its output. Without evidence it is a question, not a finding.
- **Patterns.** When the same problem appears in several places, write one finding, say it is a pattern, and list the places.
- **Skip** the contents of lockfiles and generated code, and anything a configured check already reports (formatting, lint, types). Run those checks and record the result instead of repeating them by hand. An unexpected change to a lockfile is still a scope question (§ 3).
- **Nits** (style or wording, no effect on behavior): at most 5, as `NBK-n: nit: …`. If there are more, add one line with the count. Nits don't need a fix or a deferral before `done`.
- **Second pass.** Before returning the report, reopen the code behind each finding and try to prove the finding wrong. Keep what holds up. List the rest under "Dropped after checking", one line each with the reason.
- **One round.** One full review, the fixes, then one re-review. The re-review looks only at the findings and at what changed since the review, and raises no new nits. If a blocking finding is still open after it, stop: the developer decides what happens next. A new full review happens only if the developer asks for one, or if the spec was revised and approved again.

## 1. Spec completeness

- [ ] `requirements.md` exists.
- [ ] `design.md` exists.
- [ ] `tasks.md` exists.
- [ ] Human approval is recorded if required.
- [ ] No unresolved TODOs remain in approved requirements unless explicitly accepted.

## 1b. Conciseness and duplication

- [ ] No content is duplicated within a spec file or across the spec's files — shared content is referenced by ID (`REQ-001`, a section anchor), not restated. Duplication is a finding.
- [ ] Spec files respect the `spec-format.md` § Conciseness budgets (Summary ≤ 3 sentences, one sentence per requirement/edge/error/criterion, design sections on one screen, ≤ ~8 tasks); no filler narrative; optional sections that do not apply are deleted. Overruns are non-blocking findings.

## 2. Requirement traceability

For every functional requirement:

- [ ] There is implementation evidence.
- [ ] There is test evidence or a documented exception.
- [ ] The behavior matches the requirement.
- [ ] Edge cases are handled.
- [ ] Error states are handled.

## 3. Design conformance

- [ ] The implementation follows `design.md`.
- [ ] Files changed are listed in the design or justified.
- [ ] Public APIs were not changed unexpectedly.
- [ ] Data/schema changes are documented.
- [ ] Rollback considerations remain valid.

## 4. Testing

- [ ] The executable acceptance tests pass, and `scripts/check.sh record` confirms they have not changed since approval.
- [ ] New tests were added where needed.
- [ ] Existing tests were updated only when justified.
- [ ] Tests assert behavior, not implementation details, unless appropriate.
- [ ] Tests fail for the right reason before implementation if using TDD.
- [ ] All configured tests pass, or failures are documented and accepted.
- [ ] If the project has a `run-and-verify` skill (in the harness's skills directory), applicable checks were run through it and the evidence (commands run, results, unverified items) is recorded.

## 5. Code quality

- [ ] Code follows project conventions.
- [ ] Error handling is appropriate.
- [ ] No unrelated refactor was introduced.
- [ ] No dead code or debug output remains.
- [ ] No secrets or credentials were introduced.

## 6. Safety

- [ ] Protected files were not modified without approval.
- [ ] Destructive operations were not added without explicit design approval.
- [ ] Security-sensitive changes were reviewed.
- [ ] External inputs are validated.
- [ ] External dependency/SDK/API/framework changes carry freshness evidence (docs checked with source and date, version constraints, deprecated APIs avoided) in the design's `External dependencies and freshness` section or in the review. Purely internal changes state `None`.

## 7. Documentation

- [ ] A documentation decision is recorded: required (with targets) or not required.
- [ ] If required: each target was updated by the documenter or justified as unaffected.
- [ ] Updated docs match the reviewed implementation — no unmerged, rejected, or speculative details.
- [ ] No secrets or internal-only URLs appear in updated documentation.
- [ ] The task is not marked `done` while `documentation_status` is `pending` and documentation is required.

## 8. Project memory and decisions

- [ ] Significant decisions settled by this task (architectural choices, rejected alternatives, workflow rules) were proposed for the decision log, or `None` is recorded in the review.
- [ ] No trivial decisions were flagged; proposed entries contain no secrets or sensitive operational data.
- [ ] Nothing was written to a decision log without developer approval of the entry text.

## 9. High-risk review

Applies when the change touches a high-risk category: security-sensitive
code, authentication/authorization, payment flows, database migrations,
infrastructure/deployment, public API changes, large cross-cutting
refactors, or data-loss risks (full policy:
`reference/deep-review-policy.md`).

- [ ] High-risk categories touched by this change are identified, or `None` is recorded.
- [ ] Changed files were compared with the high-risk block of CODEOWNERS and with `scripts/protected-paths.txt`. A match makes the change high-risk, whatever the design says, and the adversarial second pass is then required, not optional.
- [ ] For each category touched, a deeper review ran: at minimum a security-focused pass for security-relevant changes, and an adversarial second pass (independent reviewer per lens: security, correctness/edge cases, performance) where feasible.
- [ ] Paid/limited review modes (cloud deep review, automated PR review services) were used only with explicit developer approval — and their absence did not block the task (the adversarial pass is the accepted substitute, with the substitution noted).
- [ ] The deep-review output covers: security findings, performance findings, edge cases, reproduction attempts (reproduced vs theoretical, labeled), and a remediation plan with severities.
- [ ] A change that is high-risk only by category and was reviewed at the standard level has the reason recorded in `review.md`.

## 10. Decision

Choose exactly one:

- `approved`
- `needs_changes`
- `spec_revision_required`
- `blocked`

A review cannot be `approved` if a blocking requirement has no implementation or test evidence, or if a high-risk external change (auth, payments, database migrations, cloud infrastructure, framework upgrades, security-sensitive code) lacks the required freshness evidence. A task cannot be marked `done` while required documentation is pending.
