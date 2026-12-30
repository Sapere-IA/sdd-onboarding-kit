# Useful prompts for using the SDD harness

## Install SDD in a project

```text
Read `sdd-onboarding-kit/instructions.md` and configure this repository to use Spec Driven Development with this harness. Ask me all necessary questions before making project-specific decisions.
```

## Start the next SDD task

```text
Use the SDD workflow. Review `tasks.json`, select the next pending task marked with `sdd: true`, generate the spec and stop for human approval.
```

## Create a new task

```text
Create a new SDD task for: <description>. First write the spec with its acceptance tests, and do not implement anything until I approve the spec.
```

## Approve a spec

```text
approve <feature-slug>
```

Type it as the whole message, then confirm with the code it shows you (only where the approval hook is installed). Otherwise run `scripts/approve.sh <feature-slug>` in a terminal, then tell the agent: `I approved <feature-slug>; continue.` The agent can't approve for you, and a message saying you approve isn't enough. If the spec changes after you approve it, approve it again.

## Implement an approved spec

```text
Implement feature `<feature-slug>` following the approved spec strictly. Run tests and leave traceability of what you changed.
```

## Review an implementation

```text
Use the reviewer to validate the implementation of `<feature-slug>` against requirements.md, design.md and tasks.md. Run tests and tell me if it can be marked as done.
```

## Check the work

```text
Run `scripts/check.sh all` and explain what fails. Fix what you can; tell me what only I can clear.
```

You can run it yourself too. Exit 0 means everything passes, 1 means the agent can fix it, and 3 means it waits for you: a missing approval, a spec changed after approval, or a protected file.

## Run one task unattended

Needs the optional `goblin-mode` pack. First allow it, as the whole message or in a terminal:

```text
pre-authorize <feature-slug>
```

```bash
scripts/approve.sh <feature-slug> --kind pre-authorized
```

Then invoke `goblin-mode`. It takes that task to a pull request and never merges.

## Turn repeated mistakes into checks

Needs the optional `failure-learning` pack:

```text
Use the failure-learning skill to run its periodic pass. Propose the checks and add nothing until I pick.
```

## Render a spec for reading

```text
Render the spec for `<feature-slug>` so I can review it in the browser.
```

## Apply review feedback from the spec page

After marking items on `specs/<feature-slug>/spec.html` and saving (or copying) the feedback:

```text
Read the feedback for `<feature-slug>` and apply it to the spec. Show me what you changed, re-render, and delete the feedback file.
```

## Get a plain-language explanation

Invoke the `bro` skill (e.g. `/bro` where skills are slash commands), with no argument to re-explain the last answer, or with the thing you did not follow:

```text
/bro
/bro REQ-003
/bro specs/<feature-slug>/design.md
```

## Close a session

Invoke the `closing` skill before stopping, switching tasks or compacting:

```text
/closing
```

It checks that tasks, specs, decisions and memory reflect what happened, updates project memory, writes a "Resume here" handoff, commits and pushes following the git policy, and ends with "Safe to close the session" or the reason it is not. Add `no push` or `no commit` to stop earlier.

## Update the SDD harness

```text
Use the sdd-update skill to bring this project's SDD harness up to date with the latest kit version. Show me what changed before applying anything.
```

## Audit the instructions after a model change

```text
Use the sdd-update skill to run only the instruction audit. Propose the edits as a numbered list and change nothing until I pick.
```
