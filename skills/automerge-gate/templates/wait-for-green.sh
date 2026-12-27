#!/usr/bin/env bash
# automerge-gate v3: installed from ald-skills (skills/automerge-gate). Fix the skill, not only this copy.
#
# Wait until every check on a PR's CURRENT head commit has finished, then report.
# Run it in the background so the session's turn doesn't end while it waits.
#
#   .claude/automerge/wait-for-green.sh <pr-number>
#
# Green needs all of: the job $CI_JOB of the workflow file $CI_WORKFLOW, run by the pull_request
# event, successful (a check with the same name from another app does not count); every status in
# $REQUIRED_STATUSES present and successful, as a commit status and not as a check run that borrows the
# name; and nothing else pending or failed. REST only, so it works in cloud
# sessions.
#
# Exit codes: 0 green, 1 not green, 2 head moved (re-review, then wait again), 3 timeout, 64 usage.

set -uo pipefail
PR="${1:-}"
[[ "$PR" =~ ^[0-9]+$ ]] || { echo "usage: $0 <pr-number>"; exit 64; }
# shellcheck source=/dev/null
. "$(dirname "${BASH_SOURCE[0]}")/config.sh" || exit 1
INTERVAL="${INTERVAL:-30}"; MAX_POLLS="${MAX_POLLS:-60}"

head_sha() { gh api "repos/$REPO/pulls/$PR" --jq .head.sha; }
SHA=$(head_sha) || { echo "NOT GREEN: cannot read PR $PR"; exit 1; }
echo "Waiting for checks on $SHA"

# One look at everything. Fails if any call fails, and the loop simply tries again.
look() {
  RUNS=$(gh api "repos/$REPO/commits/$SHA/check-runs?per_page=100") || return 1
  STATUSES=$(gh api "repos/$REPO/commits/$SHA/status?per_page=100") || return 1
  local runs id jobs
  runs=$(gh api "repos/$REPO/actions/runs?head_sha=$SHA&event=pull_request&per_page=100") || return 1
  id=$(jq -r --arg w "$CI_WORKFLOW" '[.workflow_runs[] | select(.path == $w)] | sort_by(.created_at) | last | .id // empty' <<<"$runs") || return 1
  CI=missing
  if [ -n "$id" ]; then
    jobs=$(gh api "repos/$REPO/actions/runs/$id/jobs?per_page=100") || return 1
    CI=$(jq -r --arg j "$CI_JOB" '[.jobs[] | select(.name == $j) | .conclusion // "pending"][0] // "missing"' <<<"$jobs") || return 1
  fi
  ALL=$(jq -r '.check_runs[] | "\(.name)\t\(if .status == "completed" then .conclusion else "pending" end)"' <<<"$RUNS" &&
        jq -r '.statuses[] | "\(.context)\t\(.state)"' <<<"$STATUSES") || return 1
  MISSING=""
  for name in ${REQUIRED_STATUSES:-}; do
    jq -e --arg n "$name" 'any(.statuses[]; .context == $n)' <<<"$STATUSES" >/dev/null || MISSING="$MISSING $name"
  done
  PENDING=$(cut -f2 <<<"$ALL" | grep -c '^pending$')
  return 0
}

for ((i = 1; ; i++)); do
  if look; then
    # Past 100 the API does not show them all, so nothing can be called green.
    if [ "$(jq .total_count <<<"$RUNS")" -gt 100 ] || [ "$(jq .total_count <<<"$STATUSES")" -gt 100 ]; then
      echo "NOT GREEN $SHA: more than 100 checks"; exit 1
    fi
    [ "$PENDING" -eq 0 ] && [ -z "$MISSING" ] && [ "$CI" != missing ] && [ "$CI" != pending ] && break
    WHY="ci: $CI, pending: $PENDING, missing:${MISSING:- none}"
  else
    WHY="GitHub did not answer"
  fi
  NOW=$(head_sha) && [ "$NOW" != "$SHA" ] && { echo "HEAD MOVED $SHA -> $NOW"; exit 2; }
  [ "$i" -ge "$MAX_POLLS" ] && { echo "TIMEOUT $SHA ($WHY)"; exit 3; }
  sleep "$INTERVAL"
done

echo "$ALL"
BAD=$(cut -f2 <<<"$ALL" | grep -cvxE 'success|neutral|skipped')

# Last look: the head must not have moved since the commit we judged.
NOW=$(head_sha) || { echo "NOT GREEN $SHA: cannot confirm the head"; exit 1; }
[ "$NOW" = "$SHA" ] || { echo "HEAD MOVED $SHA -> $NOW"; exit 2; }
[ "$BAD" -eq 0 ] && [ "$CI" = success ] && { echo "GREEN $SHA"; exit 0; }
echo "NOT GREEN $SHA (ci: $CI, failed: $BAD)"; exit 1
