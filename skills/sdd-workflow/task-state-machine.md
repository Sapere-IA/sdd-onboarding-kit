# SDD task state machine

Default states:

```text
pending → spec_draft → spec_ready → human_approved → in_progress → review → done
```

Optional states:

```text
blocked
rejected
```

## State definitions

### `pending`

The task exists but no spec has been drafted.

Allowed next states:

- `spec_draft`
- `spec_ready`
- `blocked`

### `spec_draft`

The spec is being written or revised.

Allowed next states:

- `spec_ready`
- `blocked`

### `spec_ready`

The spec is complete and awaiting human approval.

Allowed next states:

- `human_approved`
- `spec_draft`
- `blocked`

Implementation is forbidden in this state.

### `human_approved`

The developer has approved the spec: `specs/<slug>/approval.json` holds a record they wrote with `scripts/approve.sh` (§ Approval). The status mirrors that record; the record is what counts.

Allowed next states:

- `in_progress`
- `spec_draft`, if approval is withdrawn or spec changes are required. A changed spec needs a new approval record.

### `in_progress`

Implementation is underway.

Allowed next states:

- `review`
- `blocked`
- `spec_draft`, if the spec is discovered to be wrong.

### `review`

Implementation is complete and under validation. The documentation phase also happens in this state: after approving the implementation, the reviewer decides whether documentation is required, the documenter updates the listed targets, and the reviewer re-checks them. The phase is tracked with task fields, not extra states:

```json
{
  "documentation_required": true,
  "documentation_status": "pending|updated|not_required",
  "documentation_targets": []
}
```

Allowed next states:

- `done`
- `in_progress`
- `spec_draft`
- `blocked`
- `rejected`

### `done`

The task is complete and should not be changed without reopening.

Allowed next states:

- none by default;
- `pending` or `spec_draft` only if the developer explicitly reopens it. New work on it needs a new approval record, even when the task is finished again in the same change.

### `blocked`

The task cannot progress without external input.

Allowed next states:

- previous state after unblock;
- `spec_draft`;
- `pending`.

### `rejected`

The review found blocking defects.

Allowed next states:

- `in_progress`;
- `spec_draft`;
- `blocked`.

## Transition rules

- Never transition from `spec_ready` to `in_progress` directly.
- Never transition to `done` without reviewer approval.
- Never transition to `done` while `documentation_required` is `true` and `documentation_status` is `pending`.
- Never transition to `done` with failing tests unless the developer explicitly accepts this exception.
- Move to `human_approved` only after reading an approval record for the task (§ Approval).
- The reviewer decides and the main conversation writes: status changes after review come from the reviewer's report (`workflow.md` § 7).
- Record reviewer decision when moving to `done`, `rejected` or `in_progress` after review.

## Approval

Approval is a record in `specs/<slug>/approval.json`, appended by `scripts/approve.sh` and run by a human only (format: `spec-format.md` § The bar, scope and approval record).

- Agents never write or edit `approval.json` and never run the approve script. Nothing else counts as approval: not a chat message saying "approved", and not a feedback file with `verdict: approve`.
- At the gate (`spec_ready`), end your message with the two ways to approve, filled in, then stop:

  ```text
  To approve: type `approve <slug>` here, or run `scripts/approve.sh <slug>` in a terminal.
  ```

  Offer the chat phrase only where the project installed the approval hook (`AGENTS.md`); otherwise offer only the command.
- When the developer says they approved, read `approval.json`. If it has a record, set `human_approved` (no other approval fields to fill). If it has none, say so and repeat the line above.
- Editing `requirements.md`, `design.md`, `acceptance-tests.md` or the files under § Executable tests after approval breaks the record: set `spec_draft` and ask for a new approval.
