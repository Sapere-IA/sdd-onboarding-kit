# Approve-by-word hook (prompt-submit, mutating, opt-in)

Lets the developer approve a spec by typing a phrase in the chat instead of
running `scripts/approve.sh` in a terminal. The record it writes is the same
one the command writes, with `"via": "prompt"`. Example only: **disabled by
default**, like every kit hook. It is the only kit hook that writes project
files, so the installer offers it and turns it on only when the developer
says yes.

## How the developer uses it

Two messages, each typed as the whole message:

1. `approve <slug>`, or `pre-authorize <slug>` for an unattended run
   (goblin-mode). The hook blocks the message, so the agent never sees it, and
   shows only the developer:
   - the spec's title and its `REQ-`/`NFR-` lines;
   - the scope (the files the task may change);
   - short hashes of the files being approved;
   - a one-time 6-character code.

   Nothing is recorded yet.
2. `approve <slug> <code>`, the line the hook showed. The hook checks that:
   - it is the same chat;
   - the code is less than 10 minutes old and is the right one (3 wrong codes
     discard it);
   - the spec has not changed since step 1.

   Then it runs `scripts/approve.sh <slug> --via prompt` and lets the message
   through. The developer sees "Recorded: …". The agent gets the record as
   context, reads `approval.json` and updates the task status, as
   `task-state-machine.md` § Approval says. By then the code in the message
   is spent.

Keywords and the code ignore case, the slug must be exact, and extra spaces
don't matter. A message of at most three words that starts with `approve` or
`pre-authorize` but matches neither step is blocked with the right phrase and
the tasks waiting for approval. That covers `approve TASK-012`, `approve` on
its own, and a misspelled slug. Longer messages ("looks good, approve
add-login") pass through untouched, and the agent answers that they are not
an approval.

## Why two steps

Harnesses also run the prompt-submit hook on prompts no human typed:
scheduled tasks, loops, subagent reports and messages from other sessions.
None of them carries a field saying where it came from. An agent could
schedule `approve <slug>` itself. The code is shown to the developer only and
is stored only as a hash, so no other prompt source can complete step 2 by
accident or as a shortcut. Step 2 also guarantees that the developer approves
what step 1 showed them, even if the agent edits the spec in the meantime.

This guards against accidents. It is not a lock against an agent that sets
out to get around it:

- A nested headless run (`claude -p "approve x"`), or running this script
  with a hand-made payload, would show the agent the code. The installer
  adds deny rules on those commands (`reference/harness-primitives.md`
  § Protected paths and deny rules).
- The pending file sits in a temp folder the agent can write.
- The harness may save the step-1 message on disk. Claude Code writes it, code
  included, to the session transcript (`~/.claude/projects/<project>/*.jsonl`)
  as soon as step 1 runs. It is not sent to the model, but an agent that opened
  the file before step 2 would see a live code. The installer adds `Read` deny
  rules on the transcripts and the prompt history.

Either way the record says `"via": "prompt"`, and CODEOWNERS on
`specs/*/approval.json` sends it to a human in review. That review is the
real boundary.

## What it writes (mutating hook)

| Write | When | Content |
|---|---|---|
| `specs/<slug>/approval.json` | step 2 succeeds | One record appended, through `scripts/approve.sh`; nothing else in the project |
| `${TMPDIR:-/tmp}/sdd-approve-<session_id>.pending` | step 1; updated on a wrong code; deleted on success, expiry, a changed spec or the third wrong code | Slug, kind, a fingerprint of the bar's hashes, the code's SHA-256 (never the code), expiry time, wrong tries. Mode 600 |

It writes nothing else. It reads `tasks.json`, the spec folder and the
files `approve.sh --dry-run` reads.

## Requirements

- `scripts/approve.sh` and `scripts/sdd-bar.sh` installed in the project.
- bash, `jq`, `git` (and `git config user.name` set: it is the approver).
- A session id in the hook payload. Without one the hook can't tie the code
  to the chat: it blocks the phrase and points to the command.
- Fails open without `jq`: the phrase reaches the agent unchecked and the
  agent answers that nothing was recorded.

## Harness support

| Harness | Event | Block | After step 2 | Status |
|---|---|---|---|---|
| Claude Code | `UserPromptSubmit` | `{"decision":"block","reason":…}`: the reason is shown to the developer (with the original prompt under it) and saved in the transcript, but not sent to the model | `systemMessage` to the developer, `additionalContext` to the agent | tested live 2026-12-30 (2.1.358) |
| Codex CLI | `UserPromptSubmit` | same JSON | same JSON | not tested live; the docs (2026-12-30) don't say whether `reason` stays out of the model's context. The hook runs only after the developer trusts it in `/hooks` |
| Cursor | `beforeSubmitPrompt` (`SDD_HOOK_OUTPUT=cursor`) | `{"continue":false,"user_message":…}` for the app, plus `decision` and `reason` for the terminal | `{"continue":true}`. No context output: the agent sees the message `approve <slug> <code>` and reads `approval.json` | not tested live. Terminal docs (2026-12-30): the reason is shown to the developer and not added to the model's context; the app's don't say, and the terminal's field name for the prompt is not documented |
| OpenCode | none usable: the `prompt` hook has no rejection | — | — | approve with the command |
| Antigravity | none: no prompt event | — | — | approve with the command |

## Installation (after explicit developer approval)

1. Copy `approve-by-word.sh` into `<harness-dir>/hooks/` and make it
   executable.
2. Wire it with the matching snippet in `hooks/settings-snippets.md`
   ("Approval by word").
3. Add the nested-headless deny rules to every installed harness, and the
   `Read` rules on transcripts and prompt history
   (`reference/harness-primitives.md` § Protected paths and deny rules).
4. Say in the project's `AGENTS.md` that the phrase works, so agents offer it
   at the gate.

Then the developer runs the proof in `instructions.md` Phase 5, typing the
phrases in the chat:

- step 1 and then step 2 write a record that `check.sh record` accepts;
- an unknown slug, a wrong code, and a code used after a spec edit are each
  blocked and write nothing;
- wherever the code appears in the harness's transcript or history files, a
  `Read` deny rule covers those files (in Claude Code it always appears).
