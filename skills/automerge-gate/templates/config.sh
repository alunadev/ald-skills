# automerge-gate v3: installed from ald-skills (skills/automerge-gate). Fix the skill, not only this copy.
#
# This project's answers. The scripts next to it are generic: change values here, not there.
# Plain assignments only. `merge.sh` refuses to run if this file differs from the main branch.

REPO="{{OWNER/REPO}}"
BASE_BRANCH="{{BASE_BRANCH}}"
MERGE_METHOD="{{MERGE_METHOD}}"          # merge | squash | rebase

# Approval, as written in the PR description. Headings may be in the project's language.
REQUEST_HEADING="Owner request"          # section with the owner's literal words and the date; empty = plan steps only
PLAN_HEADING="Plan step"                 # section with the plan document and the step
PLAN_DOCS="{{PLAN_DOCS}}"                # space-separated paths, `*` allowed; empty = chat requests only

# Review and session log
REVIEW_LOGIN="{{REVIEW_LOGIN}}"          # GitHub account the reviewer's comment is posted with
LOG_PATTERN="{{LOG_PATTERN}}"            # e.g. logs/*.md

# Green: the job must come from this workflow file, run by the pull_request event
CI_WORKFLOW=".github/workflows/ci.yml"
CI_JOB="ci"
REQUIRED_STATUSES="{{REQUIRED_STATUSES}}" # commit statuses that must exist, e.g. Vercel; may be empty

# Production. Leave PROD_URL empty if merging does not deploy.
PROD_URL="{{PROD_URL}}"
PROD_PATHS="{{PROD_PATHS}}"              # each must end in a 200; "/account>/login" also checks where it lands
PROD_STATUS="{{PROD_STATUS}}"            # commit status of the deploy (Vercel's is "Vercel"); works in the cloud
DEPLOY_ENVIRONMENT="Production"          # only used when PROD_STATUS is empty (GitHub deployments API)
