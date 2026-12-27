#!/usr/bin/env bash
# automerge-gate v3: installed from ald-skills (skills/automerge-gate). Fix the skill, not only this copy.
#
# The only way an agent merges in this repo. It checks everything that needs no judgement and,
# if all of it holds, merges the reviewed commit. Whether the PR does what was approved is the
# reviewer's call. There are no options to skip a check.
#
#   .claude/automerge/merge.sh <pr-number> <full reviewed sha>
#
# REST only: `gh pr view`, `gh pr merge` and `gh pr comment` use GraphQL, which is closed in
# Claude Code cloud sessions.
#
# Exit codes: 0 merged, 1 refused (one line, "NOT MERGED: <why>"), 64 usage.

set -uo pipefail
PR="${1:-}"; SHA="${2:-}"
[ "$#" -eq 2 ] && [[ "$PR" =~ ^[0-9]+$ ]] && [[ "$SHA" =~ ^[0-9a-f]{40}$ ]] ||
  { echo "usage: $0 <pr-number> <full reviewed sha>"; exit 64; }
refuse() { echo "NOT MERGED: $1"; exit 1; }

cd "$(dirname "${BASH_SOURCE[0]}")/../.." || refuse "repo root not found"
GATE=".claude/automerge"
# shellcheck source=/dev/null
. "$GATE/config.sh" || refuse "cannot read $GATE/config.sh"
for name in REPO BASE_BRANCH MERGE_METHOD PLAN_HEADING REVIEW_LOGIN LOG_PATTERN CI_WORKFLOW CI_JOB; do
  value="${!name:-}"
  [ -n "$value" ] && [[ "$value" != *"{{"* ]] || refuse "$name is not set in $GATE/config.sh"
done
case "${PLAN_DOCS:-}${REQUIRED_STATUSES:-}" in *"{{"*) refuse "placeholders left in $GATE/config.sh" ;; esac

# The gate that runs must be the one on the main branch, not one edited in this copy.
git fetch -q origin "$BASE_BRANCH" || refuse "cannot fetch $BASE_BRANCH"
MAIN=$(git rev-parse FETCH_HEAD) || refuse "cannot read $BASE_BRANCH"
OWN="$GATE .claude/agents/pr-gate-reviewer.md"
# shellcheck disable=SC2086
git diff --quiet "$MAIN" -- $OWN && [ -z "$(git status --porcelain -- $OWN)" ] ||
  refuse "the gate in this copy is not the one on $BASE_BRANCH (update the branch from $BASE_BRANCH)"

PULL=$(gh api "repos/$REPO/pulls/$PR") || refuse "cannot read PR $PR"
field() { jq -r "$1" <<<"$PULL"; }
[ "$(field .state)" = open ] || refuse "the PR is not open"
[ "$(field .draft)" = false ] || refuse "the PR is a draft"
[ "$(field .base.ref)" = "$BASE_BRANCH" ] || refuse "the PR does not target $BASE_BRANCH"
[ "$(field .head.repo.full_name)" = "$REPO" ] || refuse "the PR comes from another repository"
[ "$(field .head.sha)" = "$SHA" ] || refuse "the current commit is not the reviewed one"

# `*` is the only wildcard, and it crosses folders. [ and ? are literal.
matches() {
  local pattern="${2//\[/\\[}"; pattern="${pattern//\?/\\?}"
  # shellcheck disable=SC2254
  case "$1" in $pattern) return 0 ;; esac
  return 1
}

# Approval: the PR quotes the owner's request with its date, or names a step of an approved plan.
# HTML comments are dropped first, so an unfilled PR template does not count.
BODY=$(field '.body // "" | gsub("\r"; "") | gsub("<!--[\\s\\S]*?(-->|\\z)"; "")')
section() { awk -v t="## $1" '{ l = $0; sub(/[ \t]+$/, "", l) } l == t { on = 1; next } /^## / { on = 0 } on' <<<"$BODY"; }
REQUEST=""; [ -n "${REQUEST_HEADING:-}" ] && REQUEST=$(section "$REQUEST_HEADING")
STEP=$(section "$PLAN_HEADING")
approved=no
# The date goes outside the quote: a date inside the owner's words is not when they said them.
grep -qE '^> *[^ >]' <<<"$REQUEST" &&
  grep -vE '^>' <<<"$REQUEST" | grep -qE '20[0-9]{2}-[0-9]{2}-[0-9]{2}' && approved=yes
set -f
for doc in ${PLAN_DOCS:-}; do matches "$STEP" "*$doc*" && approved=yes; done
set +f
[ "$approved" = yes ] ||
  refuse "the description neither quotes the owner's request with its date nor names a step of an approved plan"

# Files. A rename counts on both sides, and the list has to be complete.
FILES=$(gh api --paginate "repos/$REPO/pulls/$PR/files?per_page=100") || refuse "cannot read the PR's files"
FILES=$(jq -r '.[] | [.status, .filename, (.previous_filename // "")] | @tsv' <<<"$FILES") || refuse "cannot read the PR's files"
[ -n "$FILES" ] || refuse "the PR changes no files"
[ "$(wc -l <<<"$FILES" | tr -d ' ')" = "$(field .changed_files)" ] || refuse "the list of files is incomplete"

PATTERNS=$(git show "$MAIN:$GATE/excluded-paths.txt" | tr -d '\r' | grep -vE '^[[:space:]]*(#|$)')
[ -n "$PATTERNS" ] || refuse "$GATE/excluded-paths.txt is missing or empty on $BASE_BRANCH"
[[ "$PATTERNS" != *"{{"* ]] || refuse "placeholders left in $GATE/excluded-paths.txt"
PATTERNS="CLAUDE.md
*/CLAUDE.md
AGENTS.md
*/AGENTS.md
.claude/*
*/.claude/*
.github/*
.env*
*/.env*
$PATTERNS"
logged=no
while IFS=$'\t' read -r status file previous; do
  while IFS= read -r pattern; do
    for path in "$file" "$previous"; do
      [ -n "$path" ] && matches "$path" "$pattern" && refuse "$path needs the owner ($pattern)"
    done
  done <<<"$PATTERNS"
  [ "$status" != removed ] && matches "$file" "$LOG_PATTERN" && logged=yes
done <<<"$FILES"
[ "$logged" = yes ] || refuse "no session-log entry ($LOG_PATTERN)"

# Review: the latest verdict decides, and it has to be about this commit. Only lines 3 and 4 of
# the reviewer's format count, so a PASS quoted further down approves nothing.
COMMENTS=$(gh api --paginate "repos/$REPO/issues/$PR/comments?per_page=100") || refuse "cannot read the comments"
VERDICT=$(jq -rs --arg login "$REVIEW_LOGIN" \
  '[.[][] | select(.user.login == $login and (.body | startswith("## Automerge gate review")))] | last | .body // empty' \
  <<<"$COMMENTS" | tr -d '\r') || refuse "cannot read the comments"
[ -n "$VERDICT" ] || refuse "no review from pr-gate-reviewer"
[ "$(sed -n 3p <<<"$VERDICT")" = "VERDICT: PASS" ] || refuse "the latest review is not a PASS"
[ "$(sed -n 4p <<<"$VERDICT")" = "Reviewed head: $SHA" ] || refuse "the latest review is about another commit"

GREEN=$(MAX_POLLS=1 "$GATE/wait-for-green.sh" "$PR")
grep -qx "GREEN $SHA" <<<"$GREEN" || refuse "checks: $(tail -n 1 <<<"$GREEN")"

# `sha` makes GitHub refuse if another commit landed in the meantime.
MERGED=$(gh api -X PUT "repos/$REPO/pulls/$PR/merge" -f sha="$SHA" -f merge_method="$MERGE_METHOD" --jq .sha) ||
  refuse "GitHub refused the merge"
echo "MERGED PR $PR as $MERGED"

# Delete the branch only if it still sits on the merged commit and no open PR is based on it.
BRANCH=$(field .head.ref)
if [ "$(gh api "repos/$REPO/git/ref/heads/$BRANCH" --jq .object.sha 2>/dev/null)" = "$SHA" ] &&
  [ "$(gh api -X GET "repos/$REPO/pulls" -f state=open -f base="$BRANCH" --jq length 2>/dev/null)" = 0 ]; then
  gh api -X DELETE "repos/$REPO/git/refs/heads/$BRANCH" >/dev/null 2>&1 || echo "(branch $BRANCH not deleted)"
fi
exit 0
