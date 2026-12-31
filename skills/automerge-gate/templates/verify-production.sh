#!/usr/bin/env bash
# automerge-gate v3: installed from ald-skills (skills/automerge-gate). Fix the skill, not only this copy.
#
# After a merge: wait for the production deployment of the merge commit, then check the live
# site. Run it in the background, like wait-for-green.sh. Values come from config.sh.
#
#   .claude/automerge/verify-production.sh <pr-number>
#
# It proves the site answers, not that the changed screen works behind a login.
#
# Exit codes: 0 live, 1 deployment failed, 2 deployed but a page is wrong, 3 timeout,
#             4 deployed but this session's network cannot reach the site, 64 usage or not merged.

set -uo pipefail
PR="${1:-}"
[[ "$PR" =~ ^[0-9]+$ ]] || { echo "usage: $0 <pr-number>"; exit 64; }
# shellcheck source=/dev/null
. "$(dirname "${BASH_SOURCE[0]}")/config.sh" || exit 1
[ -n "${PROD_URL:-}" ] || { echo "PROD_URL is empty: merging does not deploy, nothing to verify"; exit 0; }
INTERVAL="${INTERVAL:-20}"; MAX_POLLS="${MAX_POLLS:-45}"

SHA=$(gh api "repos/$REPO/pulls/$PR" --jq 'if .merged then .merge_commit_sha else "" end') ||
  { echo "cannot read PR $PR"; exit 3; }
[ -n "$SHA" ] || { echo "PR $PR is not merged"; exit 64; }
echo "Waiting for the production deployment of $SHA"

# The commit status works in cloud sessions; the deployments API does not.
deploy_state() {
  if [ -n "${PROD_STATUS:-}" ]; then
    gh api "repos/$REPO/commits/$SHA/status?per_page=100" |
      jq -r --arg c "$PROD_STATUS" '[.statuses[] | select(.context == $c) | .state][0] // "missing"'
  else
    local id
    id=$(gh api -X GET "repos/$REPO/deployments" -f sha="$SHA" -f environment="${DEPLOY_ENVIRONMENT:-Production}" --jq '.[0].id // empty') || return 1
    [ -n "$id" ] || { echo missing; return 0; }
    gh api "repos/$REPO/deployments/$id/statuses" --jq '.[0].state // "missing"'
  fi
}

for ((i = 1; ; i++)); do
  STATE=$(deploy_state) || STATE="unknown"
  case "$STATE" in
    # inactive: it went live and a newer deployment has already replaced it.
    success | inactive) break ;;
    failure | error) echo "DEPLOY FAILED $SHA"; exit 1 ;;
  esac
  [ "$i" -ge "$MAX_POLLS" ] && { echo "TIMEOUT: deployment of $SHA is \"$STATE\""; exit 3; }
  sleep "$INTERVAL"
done

BASE="${PROD_URL%/}"; BAD=0
ERR=$(mktemp); trap 'rm -f "$ERR"' EXIT
for entry in ${PROD_PATHS:-/}; do
  path="${entry%%>*}"; lands=""
  [[ "$entry" == *">"* ]] && lands="${entry#*>}"
  if ! RESULT=$(curl -sS -o /dev/null -L --max-time 20 -w '%{http_code} %{url_effective}' "$BASE$path" 2>"$ERR"); then
    cat "$ERR"
    # Only the session proxy's refusal means "unknown". A timeout or a redirect loop is a broken site.
    if grep -qE 'CONNECT tunnel failed|from proxy after CONNECT' "$ERR"; then
      echo "DEPLOYED $SHA, but this session cannot reach $BASE$path"; exit 4
    fi
    echo "$path -> no answer"; BAD=$((BAD + 1)); continue
  fi
  echo "$path -> $RESULT"
  final="${RESULT#* }"; final="${final%%\?*}"
  [ "${RESULT%% *}" = 200 ] && { [ -z "$lands" ] || [ "$final" = "$BASE$lands" ]; } || BAD=$((BAD + 1))
done

[ "$BAD" -eq 0 ] && { echo "LIVE $SHA"; exit 0; }
echo "DEPLOYED $SHA, BUT A PAGE IS WRONG"; exit 2
