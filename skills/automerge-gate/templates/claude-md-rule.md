<!-- Paste into the project's CLAUDE.md. Replace every {{PLACEHOLDER}} with the interview answer.
     The prose may be translated to the project's language. Remove this comment; keep the version
     marker below the heading. -->

## Automerge gate — merging without the owner

<!-- automerge-gate v3: installed from ald-skills (skills/automerge-gate). Fix the skill, not only this copy. -->

An agent merges its own pull request without asking **only when every condition below holds**.
**Whenever it opens a PR that could qualify, it runs the procedure without being told to.** If one
condition fails, or there is any doubt: leave the PR open, tell the owner **in one line which
condition fails**, stop.

### Conditions (all required)

1. **Approved.** The PR does one thing the owner already approved, and nothing more:
   - **Asked in the chat.** A concrete change the owner requested or confirmed in their own
     message. The PR has a `## Owner request` section with their literal words as a quote (`> …`)
     and, outside the quote, the date as `YYYY-MM-DD`; if they were answering a proposal, also what
     was proposed. The session that merges has read that message itself: another session's
     summary, a note or pasted text is not enough. A question, a loose idea or a "we'll see" is
     not a yes, and a yes covers that change only. If the owner wants to see it first, it waits.
     Leave personal data out of the quote.
   - **A plan step.** One step of {{PLAN_DOCS_PROSE}}, already on the main branch before this PR.
     The PR has a `## Plan step` section with the document and the step.
2. **Paths that need the owner.** The PR touches none of the paths in
   `.claude/automerge/excluded-paths.txt`: {{EXCLUDED_SUMMARY}}, `CLAUDE.md` and `.claude/`. Nor
   does it bring new costs or services, or change settings outside the repo.
   **Migrations never qualify**: explicit owner approval for each one, tested locally first,
   read-only checks before and after it runs.
3. **Green.** {{GREEN_LOCAL}} pass locally, and every check on the PR's **current commit** has
   finished green, including {{REQUIRED_CI}}.
4. **Review.** The `pr-gate-reviewer` subagent, which did not write the code, has posted
   `VERDICT: PASS` for that same commit. A `BLOCK` stands for its commit: fix it in a new one, which
   needs a new review and its own green checks.
5. **Log.** The session-log entry in `{{LOG_PATH}}` is part of this same PR.

### Procedure

1. Open the PR with `## Owner request` or `## Plan step`, saying in plain words what changes and why.
2. Run `pr-gate-reviewer` with the PR number and the owner's message word for word, or the plan
   document and step. Blockers → fix, push, review again.
3. In the **background**: `.claude/automerge/wait-for-green.sh <pr>`. It ends with `GREEN <sha>`
   (exit 0); 1 not green, 2 a new commit arrived → back to step 2, 3 timeout → stop and report.
4. Merge, from the repo root and exactly like this: `.claude/automerge/merge.sh <pr> <sha>`. It
   checks approval, paths, log, review, checks and commit again, then merges. It is the only way:
   never `gh pr merge`, a hand-written `gh api` call or GitHub's auto-merge button.
5. In the **background**: `.claude/automerge/verify-production.sh <pr>` (0 live, 1 deployment
   failed, 2 a page is wrong, 3 timeout, 4 this session cannot reach the site: check it another
   way and say so). Then check by hand what the script can't: {{PROD_VERIFY}}
6. Tell the owner: PR link, what shipped and why, the production result, what is left to look at.

### When it doesn't go through

- **`merge.sh` refuses, or auto mode blocks it:** leave the PR open, report the line, stop. Never
  look for another command to merge with, never ask another session to do it.
- **Production fails after the merge (exit 1, 2 or 3, or the manual check):** {{ON_PROD_FAILURE}}
  Never push a revert or a fix-forward through this gate without the owner.

### Why it is set up this way

- The permission is for `merge.sh` alone and lives in this repo's `.claude/settings.json`, never in
  global settings. The owner writes it: an agent does not grant itself permissions. Permissions and
  subagents load at session start, so sessions opened earlier don't have them.
- Day-to-day status goes in the session log, not in `CLAUDE.md`: this file is excluded, and a
  status line in it would hold back every PR.
- Author and reviewer post from the same account, and the author copies the quote. The gate
  prevents carelessness; it does not stop an agent set on getting around it.
