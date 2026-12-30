# Branch-protection checklist

The installer prints the section for the project's code host, with the default branch and the job name filled in. **A human applies it in the host's settings.** The kit and its agents never change host settings. Without these rules the check and CODEOWNERS only report: nothing stops a merge.

Setting names checked against the hosts' docs on 2026-12-30. If a name differs in the interface, look for the closest one.

## GitHub

Settings > Rules > Rulesets, a branch ruleset targeting the default branch (or a classic branch protection rule). On private repositories, check first that the plan includes branch rules.

- [ ] Require a pull request before merging.
- [ ] In it: at least 1 approval, review from code owners, and **Dismiss stale pull request approvals when new commits are pushed**.
- [ ] In it: conversation resolution before merging.
- [ ] **Require status checks to pass before merging**: add `sdd-check`, with GitHub Actions as its expected source, so nothing else can report that name. The check appears in the list after its first run.
- [ ] **Require branches to be up to date before merging**.
- [ ] **Block force pushes**.
- [ ] No exceptions for admins: an empty bypass list (ruleset), or **Do not allow bypassing the above settings** (classic). The agent pushes with your account, so an exception for you is an exception for the agent.
- [ ] Deploy keys and secrets live in an environment that only the default branch can use, never in repository secrets.

**Working alone:** GitHub doesn't let you approve your own pull request, and the agent's pull requests are opened with your account. Leave out the approval and the code-owner review, and read the diff before you merge. Do this only if merging doesn't deploy. Otherwise have the agent open pull requests from a separate account.

## GitLab

Items marked (Premium) need GitLab Premium or Ultimate. That includes CODEOWNERS: on Free, the file is only documentation.

- [ ] Settings > Repository > Branch rules, default branch: **Allowed to push and merge** set to no one, **Allowed to merge** set to maintainers, **Allowed to force push** off.
- [ ] Settings > Merge requests > Merge checks: **Pipelines must succeed** on, and **Skipped pipelines are considered successful** off.
- [ ] Same place: all threads must be resolved.
- [ ] (Premium) Branch rule: **Code owner approval** on.
- [ ] (Premium) Approval settings: **Remove all approvals when commits are added to the source branch**, **Prevent approval by merge request creator** and **Prevent approvals by users who add commits**.
- [ ] Deploy variables are protected, and deploys use a protected environment that only the default branch can reach.

**Working alone, or on Free:** no approval can be required, so read the diff before you merge. Do this only if merging doesn't deploy.

## Another host

Find the equivalent of each of these, and record in `decisions/answers.md` any the host lacks:

- [ ] Changes reach the default branch only through a pull request.
- [ ] The `sdd-check` job must pass, and a skipped run doesn't count as a pass.
- [ ] A code owner approves changes to protected paths, and new commits cancel old approvals.
- [ ] Review threads are resolved, and the branch is up to date.
- [ ] No force pushes, and no exceptions for admins.
- [ ] Deploy credentials are out of reach of pull request code.

## Prove it

- [ ] Open a pull request that breaks a test on purpose. The check must fail and the merge must be blocked. Close it without merging.
