---
name: automerge-gate
description: Installs or updates a "merge without the owner" gate in a project — a CLAUDE.md rule, a merge script that checks every condition and is the only thing allowed to merge, a read-only Sonnet reviewer subagent, scripts that wait for green checks and verify the production deploy, and a minimal CI workflow when the repo has none — so agents can merge their own PR for something the owner asked for in the chat or an approved plan step when it is green, reviewed and outside excluded paths. Works in cloud sessions. Use when the owner wants agents to merge approved work without them, or to bring an existing install up to the current version. Hands over as a PR the owner merges by hand.
disable-model-invocation: true
---

# Automerge gate

**Current version: v3** (history in `CHANGELOG.md`).

Lets an agent merge its own pull request without the owner, under conditions narrow enough
that the owner can trust it: one thing the owner approved, no sensitive paths, green on the current
commit, an independent review with no blockers, and a log entry in the same PR. After the
merge, the same agent checks that production is live. Everything else stays manual.

This skill **installs** the gate in the current project, or **updates** an existing install
(`/automerge-gate update`, section 6). It never merges anything, and never merges its own
install or update: that PR grants a permission, so the owner merges it by hand.

## What gets installed

| File | From | Purpose |
|---|---|---|
| `CLAUDE.md` (new section) | `templates/claude-md-rule.md` | The conditions and the procedure every session follows |
| `.claude/agents/pr-gate-reviewer.md` | `templates/pr-gate-reviewer.md` | Read-only reviewer on Sonnet; posts its verdict on the PR |
| `.claude/automerge/config.sh` | `templates/config.sh` | This project's answers; the only script file to edit |
| `.claude/automerge/excluded-paths.txt` | `templates/excluded-paths.txt` | Paths that always need the owner |
| `.claude/automerge/merge.sh` | `templates/merge.sh` | The only way to merge: re-checks every condition, then merges |
| `.claude/automerge/wait-for-green.sh` | `templates/wait-for-green.sh` | Waits for the current head's checks in the background |
| `.claude/automerge/verify-production.sh` | `templates/verify-production.sh` | After the merge, waits for the production deploy and checks the live URL |
| `.github/workflows/ci.yml` | `templates/ci.yml` | **Only if the repo has no CI**: lint, typecheck, test, build on every PR |
| `.github/dependabot.yml` | `templates/dependabot.yml` | With `ci.yml`: keeps its pinned action SHAs current |
| `.claude/settings.json` | **written by the owner** | `"allow": ["Bash(.claude/automerge/merge.sh *)"]` |

Every installed file carries the marker `automerge-gate v<N>`, so anyone can see which version
a project runs and what it is missing.

## 1. Interview

Read first, then ask: `CLAUDE.md`, `package.json` (or the stack's equivalent), `.github/workflows/`,
the deploy config, and what reports on the main branch's last commit
(`gh api repos/<owner>/<repo>/commits/<main sha>/check-runs` and `…/status`). Use what you find as
each question's default. Ask in one round, short, default shown, and accept "default" as an
answer.

1. **What counts as approved.** Default: both what the owner asks for or confirms in the chat,
   quoted in the PR, and the steps of the plan the repo already uses (`DESIGN_PLAN.md`,
   `docs/product/PRD.md`, `PLAN.md`). No plan → `PLAN_DOCS` stays empty and only chat requests
   qualify. Plan steps only → empty `REQUEST_HEADING` and drop the chat bullet from the rule;
   say that whatever is asked for on the fly will then wait for the owner.
2. **Excluded paths.** Start from `templates/excluded-paths.txt`, trimmed to what exists in this
   repo. Then look for what the generic patterns miss: files that decide who is signed in or what
   they may see, server code outside `api/`, clients with secret keys, scripts that load
   production data, and test setup that could switch the checks off. Read them; don't guess from
   names. `CLAUDE.md`, `.claude/`, `.github/` and `.env*` are excluded by the script itself.
3. **Green.** Local commands that must pass (default: the repo's `build` and `test` scripts), the
   CI workflow file and job that must be green (`CI_WORKFLOW`, `CI_JOB`), and any commit status
   that must exist, such as a Vercel preview (`REQUIRED_STATUSES`). Whatever else reports on the
   commit has to finish green too.
   **No CI workflow in the repo?** Offer `templates/ci.yml`: workflow file `ci.yml`, job `ci`.
   Without CI there is no trusted check, so nothing would ever qualify.
4. **Production.** Does a merge to the main branch deploy? If not, leave `PROD_URL` empty; the
   script then says there is nothing to verify. If it does:
   - **How the deploy is seen.** Default: the commit status the host posts (`PROD_STATUS`,
     `Vercel` for Vercel); it is one of the contexts in
     that commit's `/status`. A host
     that only reports GitHub deployments works too (empty `PROD_STATUS`, `DEPLOY_ENVIRONMENT`),
     but not from a cloud session. Neither → leave the check manual and say so.
   - **Public production URL** (`PROD_URL`). Default: the one in `CLAUDE.md` or the deploy
     config. Use the public address: per-deployment URLs and previews are often behind the
     host's login and answer 401.
   - **Paths to check** (`PROD_PATHS`). Default: `/` plus the main screens. For an app behind a
     login, `/account>/login` checks that the page answers and ends at the login.
   - **What to check by hand** after the script: default, the changed screen or endpoint
     behaves as approved.
   - **If production fails** (`ON_PROD_FAILURE`). Default: "Tell the owner at once with the
     script's output and what you saw." Only if the owner says so: "Roll back to the previous
     production deployment in the host (Vercel: Instant Rollback), then tell the owner." A
     rollback in the host changes no code; a revert or fix-forward never goes through the gate.
5. **Session log.** Where the log entry goes. Default: whatever the repo already uses
   (`logs/`, `log.md`, `progress.txt`, `CHANGELOG.md`); for a repo with none yet, `logs/`, one
   new file per entry.

Also ask the merge style if the repo shows no clear one (default `squash`), and whether the
project lives on Claude Code cloud sessions: their network settings must allow the production
address, or the last check can only say "deployed, not reachable from here".

## 2. Write the rule

Fill `templates/claude-md-rule.md` with the answers and append it to the project's `CLAUDE.md`
as its own section. Keep the conditions as written; only the placeholders and the language
change. If you translate the two PR headings, set `REQUEST_HEADING` and `PLAN_HEADING` to match.
Remove the template's leading HTML comment, keep the version marker under the heading. If
`CLAUDE.md` also holds day-to-day status, propose moving it to the session log: the file is
excluded, so every PR that updates it waits for the owner. If `CLAUDE.md` is a symlink target
for `AGENTS.md`, that's fine: the rule should apply to every agent.

## 3. Install the reviewer, the scripts and, if needed, CI

- Copy `templates/pr-gate-reviewer.md` to `.claude/agents/pr-gate-reviewer.md`. It reads the
  project's answers from `config.sh`, `excluded-paths.txt` and `CLAUDE.md`. Add project-specific
  checks (the auth helper every page must call, say) to its list; keep the verdict format.
- Copy `merge.sh`, `wait-for-green.sh`, `verify-production.sh`, `config.sh` and
  `excluded-paths.txt` to `.claude/automerge/`, and `chmod +x` the first three. Fill in
  `config.sh` and `excluded-paths.txt`; leave the three scripts as they are.
- Run `tests/run.sh` from this skill if you touched a script. It uses a fake GitHub.
- Only if the repo has no CI: copy `templates/ci.yml` to `.github/workflows/ci.yml` and
  `templates/dependabot.yml` to `.github/dependabot.yml`. Adapt the run steps, Node version and
  package manager to the repo; keep the workflow name, the job id `ci`, `permissions:
  contents: read` and the SHA-pinned actions. If the repo already has CI, leave it alone and
  use its workflow and job names in the rule.

About the reviewer's tools: Claude Code's `tools` field allows or removes a whole tool; it
cannot limit Bash to a few `gh api` calls. The agent needs Bash for `gh`, so its
read-only-ness is enforced by its prompt plus `disallowedTools: Write, Edit, NotebookEdit`.
Check the current subagent docs (code.claude.com/docs/en/sub-agents) if this file format seems
out of date.

## 4. The permission — the owner writes it

The merge needs this in the **project's** `.claude/settings.json`:

```json
{
  "permissions": {
    "allow": ["Bash(.claude/automerge/merge.sh *)"]
  }
}
```

If the file exists, it goes into the existing `permissions.allow` array. **It replaces
`Bash(gh pr merge *)`** from v1 or v2: with both, an agent could still merge around the script.

- **The owner creates or edits this file, not you.** Auto mode blocks an agent granting itself
  a permission as self-modification, and it is right to. Show the owner the exact JSON, wait
  until they have saved it, then you may stage and commit the file as they wrote it. Do not
  retry or reword around a block.
- **Never global.** Not `~/.claude/settings.json`, not `settings.local.json`. The rule is
  per-repo, reviewed and versioned with the code it governs.
- **It has to reach the main branch.** Worktree and fresh sessions read `.claude/` from the
  branch they start on. Until the install PR is merged, no session can merge anything.

**What it does not cover.** Without GitHub branch protection (GitHub Pro on private repos),
nothing on the server stops a merge made another way; the rule forbids it and the script is the
only merge command allowed. Say this to the owner when you show the JSON.

## 5. Hand over as a PR

Commit everything on a branch (`chore/automerge-gate`), push, and open a PR. The body says:

- what the gate allows, the excluded paths and the green definition, in plain words;
- how production gets verified, and what happens if it fails;
- that it grants a merge permission, so **the owner merges it by hand**, after saving
  `.claude/settings.json` on the same branch;
- how to test it (below).

If the PR adds `ci.yml`, its own `ci` check must pass before the owner merges it.

Then stop. Never merge this PR, never ask another session to.

## 6. Update an existing install

Improvements come from running the gate in real projects, so copies drift: a project gets a
fix and the skill doesn't, or the skill improves and older installs stay behind. Two rules:

- **A fix to the gate in a project is not done until it is in this skill.** Port it here in
  the same piece of work, bump the version, add a `CHANGELOG.md` entry and a line under
  "Lessons from running this".
- **Older installs are brought forward with `/automerge-gate update`.**

The update, in a project:

1. **Find the installed version.** `grep -rn "automerge-gate v" CLAUDE.md .claude .github`. No
   marker means a pre-v2 install or a hand-written rule (the gate described in prose in
   `CLAUDE.md`, maybe without the scripts or the reviewer): treat it as a fresh install that
   keeps the project's own answers.
2. **Read `CHANGELOG.md`** from the installed version to the current one; that list is what
   the PR will bring.
3. **Look for local improvements first.** Compare each installed generic file (scripts,
   reviewer, `ci.yml`) with the template of the version it claims. A difference that isn't a
   filled placeholder is a project improvement: show it to the owner, and if it is worth
   keeping, port it to the skill before going on.
4. **Re-fill, don't overwrite.** Take the project's answers from its current section
   (plan, excluded paths, checks, workflow, production URL, log path, merge style) and fill
   the current templates and `config.sh` with them. Ask only for placeholders that are new since the installed
   version. Never drop an excluded path the project had.
5. **Replace the generic files** with the current templates. Do not add `ci.yml` if the repo
   already has CI.
6. **Hand over as a PR** (`chore/automerge-gate-v<N>`), with the changelog entries in the body
   and the diff of the `CLAUDE.md` section. It touches `CLAUDE.md` and `.claude/`, so the owner
   merges it by hand. If the permission itself needs to change, the owner writes it (section 4).

This repo is public: when porting a fix here, leave out the project's name, addresses, paths,
accounts and data.

## After it lands — tell the owner

- **Start a fresh session to use it.** Permissions and subagents load at session start; a
  session opened before the merge can't merge and won't see the reviewer.
- **First real run:** ask for something small that touches no excluded path and watch it once:
  reviewer comment posted, checks waited for in the background, `MERGED PR …`,
  `verify-production.sh` output, report with the PR link.
- **Negative test:** a change that touches an excluded path must stop at an open PR.

## Lessons from running this

- **Wait in the background.** Run `wait-for-green.sh` as a background command. A foreground
  `sleep` loop, or none, ends the turn while checks are still pending and the merge never
  happens.
- **Checks belong to a commit.** A fix pushed after review makes the earlier green and the
  earlier review stale. Re-review, wait for the new commit's checks, then merge.
- **A blocked merge is an answer.** If auto mode refuses the merge, the right move is to stop
  with the PR open, not to find another route.
- **A rule about plan steps goes quiet once the plan is built.** In one project no PR went
  through the gate for weeks: the work had moved from the plan to the chat, and nothing asked for
  there counted. Hence the chat condition, with the quote as the trace.
- **An agent that doesn't run the gate looks like a gate that refused.** In those same PRs there
  was no trace of the reviewer either. Hence "without being told to", and the one line saying
  which condition fails.
- **GraphQL is closed in cloud sessions.** `gh pr view`, `gh pr comment` and `gh pr merge` answer
  403 there. Everything here uses `gh api` with REST paths.
- **Fail closed.** A list that cannot be read, an empty request section, or a BLOCK verdict that
  quotes a PASS must refuse. An early `merge.sh` let all three through; the reviewer caught it
  before it was merged.
- **A check name proves nothing.** Any app can publish a check called `ci`. The required job counts
  only when it comes from the trusted workflow file and the `pull_request` event.
- **Tie the merge to the reviewed commit.** The merge call carries the reviewed `sha`, so GitHub
  refuses if a push landed after the review and the green.
- **"Cannot reach the site" is not "the site is down".** A cloud session's network may block the
  production address. That gets its own exit code, so nobody rolls back a healthy deploy.
- **Copies drift.** Two projects fixed the same v2 problems separately, each with something the
  other lacked. Hence the version marker, the update mode, the porting rule (section 6) and
  `config.sh`, which keeps the scripts identical everywhere.
- **Check the public URL.** On Vercel, previews and per-deployment URLs sit behind Vercel's
  login, so only the public production URL proves the site is live.
