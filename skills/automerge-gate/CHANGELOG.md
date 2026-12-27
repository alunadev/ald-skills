# automerge-gate changelog

What each version brings to a project. `/automerge-gate update` reads this from the
installed version to the current one.

## v3 (2026-12-27)

- **What the owner asks for in the chat counts as approved**, quoted in the PR with its date, not
  only the steps of a plan. The rule now tells agents to run the gate whenever a PR could
  qualify, and to say in one line which condition fails when it doesn't.
- **`merge.sh` is the only way to merge.** It re-checks approval, excluded paths, log entry,
  review, checks and commit, then merges. It first confirms that the gate in the working copy is
  the one on the default branch, before reading its config. A `BLOCK` stands for its commit. The
  permission is for that script:
  `Bash(.claude/automerge/merge.sh *)` **replaces** `Bash(gh pr merge *)`; the owner edits
  `.claude/settings.json`.
- **Works in cloud sessions.** Scripts and reviewer use only the REST API.
- **`config.sh` and `excluded-paths.txt`** hold the project's answers; the scripts are the same in
  every project. `wait-for-green.sh` and `verify-production.sh` now take only the PR number.
- **Production check:** reads the host's commit status, can check where a page lands
  (`/account>/login`), and says apart when the session's network cannot reach the site (exit 4).
- **Reviewer:** blocks weakened tests and new costs, reads plan and excluded paths from the main
  branch.
- `tests/run.sh`: the scripts against a fake GitHub.

Updating from v2: move the answers in the old rule to `config.sh` and `excluded-paths.txt`, and
delete the `gh pr merge` permission. A project that already wrote its own `merge.sh` keeps its
excluded paths and any project-specific reviewer checks.

## v2 (2026-11-10)

- **Checks tied to one commit.** `wait-for-green.sh` reads the head and its checks in one call
  and re-checks the head before printing `GREEN`.
- **Required checks must come from the trusted workflow.** Only a `CheckRun` whose
  `workflowName` equals `REQUIRED_WORKFLOW` (default `CI`) counts. New rule placeholder:
  `{{REQUIRED_WORKFLOW}}`.
- **Merge tied to the reviewed commit.** `gh pr merge <pr> {{MERGE_FLAGS}} --match-head-commit
  <sha>`, never `--admin` or `-R`.
- **Production verified by a script.** New `verify-production.sh`: waits for the GitHub
  deployment of the merge commit, then checks the public URL. New rule placeholders:
  `{{PROD_URL}}`, `{{DEPLOY_ENVIRONMENT}}`, `{{PROD_PATHS}}`, `{{ON_PROD_FAILURE}}`.
- **Minimal CI when the repo has none.** `ci.yml` (SHA-pinned actions, read-only token) and
  `dependabot.yml` to keep the pins current.
- **Version markers** in every installed file, and the update mode.

## v1 (2026-11-03)

First version: `CLAUDE.md` rule, `pr-gate-reviewer`, `wait-for-green.sh`, repo-scoped merge
permission. Installs from this version carry no version marker.
