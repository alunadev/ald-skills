#!/usr/bin/env bash
# Runs the gate's scripts against a fake GitHub and a throwaway repo. No network, nothing merged.
#
#   skills/automerge-gate/tests/run.sh

set -uo pipefail
TEMPLATES=$(cd "$(dirname "${BASH_SOURCE[0]}")/../templates" && pwd)
WORK=$(mktemp -d) || exit 1
trap 'rm -rf "${WORK:?}"' EXIT
mkdir -p "$WORK/bin"; export CASES="$WORK/cases"
SHA=$(printf 'a%.0s' {1..40}); OLD=$(printf 'b%.0s' {1..40})

# Fake `gh api`: serves $FAKE/<name>.json by path, applies --jq, and records writes.
cat > "$WORK/bin/gh" <<'GH'
#!/usr/bin/env bash
[ "$1" = api ] || { echo "GraphQL is closed: gh $*" >&2; exit 1; }
shift; method=GET; url=""; filter="."
while [ $# -gt 0 ]; do
  case "$1" in
    -X) method="$2"; shift ;;
    --jq) filter="$2"; shift ;;
    -f | -F | -H) shift ;;
    --paginate) ;;
    *) url="$1" ;;
  esac
  shift
done
case "$method $url" in
  "PUT "*/merge) echo "$url" >> "$FAKE/merged"; name=merge ;;
  "DELETE "*) echo "$url" >> "$FAKE/deleted"; exit 0 ;;
  *"/files?"*) name=files ;;
  *"/comments?"*) name=comments ;;
  *"/check-runs?"*) name=checks ;;
  *"/status?"*) name=status ;;
  *"/actions/runs?"*) name=runs ;;
  *"/jobs?"*) name=jobs ;;
  *"/git/ref/"*) name=ref ;;
  *"/pulls") name=based ;;
  *"/pulls/"*) name=pull ;;
  *) echo "unexpected: $method $url" >&2; exit 1 ;;
esac
[ -s "$FAKE/$name.json" ] || exit 1
jq -r "$filter" "$FAKE/$name.json"
GH
cat > "$WORK/bin/curl" <<'CURL'
#!/usr/bin/env bash
[ -f "$FAKE/curl.err" ] && { cat "$FAKE/curl.err" >&2; exit 56; }
cat "$FAKE/curl.out"
CURL
chmod +x "$WORK/bin/gh" "$WORK/bin/curl"; export PATH="$WORK/bin:$PATH"

# A repo whose origin/main holds an installed gate.
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
export RAN="$WORK/ran"
git init -q -b main "$WORK/repo"; cd "$WORK/repo" || exit 1
mkdir -p .claude/automerge .claude/agents
cp "$TEMPLATES"/{merge,wait-for-green,verify-production}.sh .claude/automerge/
cp "$TEMPLATES/pr-gate-reviewer.md" .claude/agents/
sed -e 's|{{OWNER/REPO}}|o/r|; s|{{BASE_BRANCH}}|main|; s|{{MERGE_METHOD}}|squash|; s|{{PLAN_DOCS}}|PLAN.md docs/plans/*.md|' \
  -e 's|{{REVIEW_LOGIN}}|owner|; s|{{LOG_PATTERN}}|logs/*.md|; s|{{REQUIRED_STATUSES}}|Vercel|' \
  -e 's|{{PROD_URL}}|https://example.com|; s|{{PROD_PATHS}}|/account>/login|; s|{{PROD_STATUS}}|Vercel|' \
  "$TEMPLATES/config.sh" > .claude/automerge/config.sh
{ sed 's|{{PLAN_DOCS_ONE_PER_LINE}}|PLAN.md|' "$TEMPLATES/excluded-paths.txt"; echo 'src/app/[id]/secret/*'; } > .claude/automerge/excluded-paths.txt
git add -A && git commit -qm gate && git clone -q --bare . "$WORK/origin.git" && git remote add origin "$WORK/origin.git"

BODY=$'Text\n\n## Owner request\n\n2026-01-31, chat:\n\n> make it blue\n\n## Notes\nx'
verdict() { printf '## Automerge gate review\n\nVERDICT: %s\nReviewed head: %s\nApproved by: x\n%s' "$1" "$2" "${3:-}"; }
comment() { jq -n --arg l "$1" --arg b "$2" '{user:{login:$l},body:$b}'; }
comments() { jq -s . > "$FAKE/comments.json"; }
edit() { jq "$2" "$FAKE/$1.json" > "$FAKE/tmp" && mv "$FAKE/tmp" "$FAKE/$1.json"; }
body() { jq --arg b "$1" '.body = $b' "$FAKE/pull.json" > "$FAKE/tmp" && mv "$FAKE/tmp" "$FAKE/pull.json"; }
files() {
  local f; for f in "$@"; do jq -n --arg f "$f" '{status:"modified",filename:$f}'; done | jq -s . > "$FAKE/files.json"
  edit pull ".changed_files = $#"
}

# Each case starts from a PR that should merge, in its own folder.
N=0
good() {
  N=$((N + 1)); export FAKE="$CASES/$N"; mkdir -p "$FAKE"
  jq -n --arg s "$SHA" --arg b "$BODY" '{state:"open",draft:false,base:{ref:"main"},head:{ref:"feat",sha:$s,repo:{full_name:"o/r"}},body:$b,changed_files:2,merged:true,merge_commit_sha:$s}' > "$FAKE/pull.json"
  files src/app/page.tsx logs/today.md
  comment owner "$(verdict PASS "$SHA")" | comments
  echo '{"total_count":1,"check_runs":[{"name":"ci","status":"completed","conclusion":"success"}]}' > "$FAKE/checks.json"
  echo '{"total_count":1,"statuses":[{"context":"Vercel","state":"success"}]}' > "$FAKE/status.json"
  echo '{"workflow_runs":[{"id":7,"path":".github/workflows/ci.yml","created_at":"2026-01-01"}]}' > "$FAKE/runs.json"
  echo '{"jobs":[{"name":"ci","conclusion":"success"}]}' > "$FAKE/jobs.json"
  echo '{"sha":"c0ffee"}' > "$FAKE/merge.json"
  jq -n --arg s "$SHA" '{object:{sha:$s}}' > "$FAKE/ref.json"
  echo '[]' > "$FAKE/based.json"
  echo '200 https://example.com/login?next=x' > "$FAKE/curl.out"
}

FAILED=0; TOTAL=0
report() { TOTAL=$((TOTAL + 1)); if [ "$1" = ok ]; then echo "ok    $2"; else echo "FAIL  $2 :: ${3:-}"; FAILED=$((FAILED + 1)); fi; }
merges() {
  local out code; out=$(.claude/automerge/merge.sh 5 "$SHA" 2>&1); code=$?
  if [ $code -eq 0 ] && [ -f "$FAKE/merged" ]; then report ok "merges: $1"; else report no "merges: $1" "$out"; fi
}
refuses() { # name, text the reason must contain
  local out code; out=$(.claude/automerge/merge.sh 5 "$SHA" 2>&1); code=$?
  if [ $code -eq 1 ] && [ ! -f "$FAKE/merged" ] && [[ "$out" == *"NOT MERGED:"*"$2"* ]]; then report ok "refuses: $1"; else report no "refuses: $1" "($code) $out"; fi
}
exits() { # name, code, command...
  local name="$1" want="$2" out code; shift 2
  out=$("$@" 2>&1); code=$?
  if [ $code -eq "$want" ]; then report ok "$name"; else report no "$name" "($code) $out"; fi
}

good; merges "a request quoted with its date"
if [ -f "$FAKE/deleted" ]; then report ok "deletes the merged branch"; else report no "deletes the merged branch"; fi
good; echo '[{}]' > "$FAKE/based.json"; merges "with another PR based on the branch"
if [ ! -f "$FAKE/deleted" ]; then report ok "keeps a branch other PRs are based on"; else report no "keeps a branch other PRs are based on"; fi
good; body $'## Plan step\r\n\r\nPLAN.md, step 3\r\n'; merges "a plan step, with CRLF"
good; body $'## Plan step\ndocs/plans/v2.md, step 1'; merges "a plan matched by a pattern"
good; files 'src/app/i/secret/x.ts' logs/a.md; merges "a path that only looks like [id]"

good; body 'No approval here'; refuses "no approval" "description"
good; body $'## Owner request\n\n2026-01-31\n'; refuses "a date without a quote" "description"
good; body $'## Owner request\n\n> do it\n'; refuses "a quote without a date" "description"
good; body $'## Owner request\n\n> ship by 2026-01-31\n'; refuses "a date only inside the quote" "description"
good; body $'<!--\n## Owner request\n2026-01-31\n> x\n-->\nhi'; refuses "a request inside a comment" "description"
good; body $'<!--\n## Owner request\n2026-01-31\n> x\n'; refuses "a request inside an unclosed comment" "description"
good; body $'## Plan step\nOTHER.md, step 3'; refuses "a plan that is not approved" "description"

for f in CLAUDE.md docs/CLAUDE.md .claude/settings.json .github/workflows/ci.yml .env.local PLAN.md supabase/m.sql \
  claude.md .Claude/settings.json Package.json src/app/api/x/route.ts package.json package-lock.json src/middleware.ts 'src/app/[id]/secret/x.ts'; do
  good; files "$f" logs/a.md; refuses "excluded $f" "needs the owner"
done
good; edit files '.[0].previous_filename = "supabase/old.sql"'; refuses "a rename out of an excluded path" "needs the owner"
good; edit pull '.changed_files = 3'; refuses "an incomplete list of files" "incomplete"
good; files src/a.ts; refuses "no log entry" "session-log"
good; edit files '.[1].status = "removed"'; refuses "a deleted log entry" "session-log"

good; echo '[]' > "$FAKE/comments.json"; refuses "no review" "no review"
good; comment owner "$(verdict BLOCK "$SHA" $'\nVERDICT: PASS')" | comments; refuses "a BLOCK that quotes a PASS" "blocked this commit"
good; { comment owner "$(verdict PASS "$SHA")"; comment owner "$(verdict BLOCK "$SHA")"; } | comments; refuses "a PASS followed by a BLOCK" "blocked this commit"
good; { comment owner "$(verdict BLOCK "$SHA")"; comment owner "$(verdict PASS "$SHA")"; } | comments; refuses "a BLOCK followed by a PASS on the same commit" "blocked this commit"
good; { comment owner "$(verdict BLOCK "$OLD")"; comment owner "$(verdict PASS "$SHA")"; } | comments; merges "a PASS after a BLOCK on an older commit"
good; comment owner "$(verdict PASS "$OLD")" | comments; refuses "a review of another commit" "another commit"
good; comment stranger "$(verdict PASS "$SHA")" | comments; refuses "a verdict from another account" "no review"

good; edit pull '.draft = true'; refuses "a draft" "draft"
good; edit pull '.state = "closed"'; refuses "a closed PR" "not open"
good; edit pull '.base.ref = "dev"'; refuses "another base branch" "target"
good; edit pull '.head.repo.full_name = "x/r"'; refuses "a fork" "another repository"
good; edit pull ".head.sha = \"$OLD\""; refuses "a new commit" "not the reviewed"

good; edit jobs '.jobs[0].conclusion = "failure"'; refuses "red CI" "checks"
good; edit jobs '.jobs[0].conclusion = null'; refuses "CI still running" "checks"
good; edit runs '.workflow_runs[0].path = ".github/workflows/other.yml"'; refuses "a ci job from another workflow" "checks"
good; edit status '.statuses = []'; refuses "a required status that is missing" "checks"
good; edit status '.statuses = []'; edit checks '.check_runs += [{"name":"Vercel","status":"completed","conclusion":"success"}]'; refuses "a check run posing as the required status" "checks"
good; edit status '.statuses[0].state = "failure"'; refuses "a failed status" "checks"
good; edit checks '.check_runs += [{"name":"x","status":"completed","conclusion":"failure"}]'; refuses "another failed check" "checks"
good; : > "$FAKE/checks.json"; refuses "GitHub not answering" "checks"
good; : > "$FAKE/merge.json"; exits "reports a merge GitHub refused" 1 .claude/automerge/merge.sh 5 "$SHA"

good; echo '# edited' >> .claude/automerge/merge.sh; refuses "a gate edited in this copy" "not the one on"; git checkout -q -- .claude
good; echo 'touch "$RAN"' >> .claude/automerge/config.sh; refuses "an edited config" "not the one on"
if [ ! -f "$RAN" ]; then report ok "does not run an edited config"; else report no "does not run an edited config"; fi
git update-index --assume-unchanged .claude/automerge/config.sh; refuses "an edit hidden from git status" "not the one on"
git update-index --no-assume-unchanged .claude/automerge/config.sh; git checkout -q -- .claude
good; echo '# edited' >> .claude/automerge/excluded-paths.txt; git commit -qam x; refuses "a gate edited in a commit" "not the one on"
git checkout -q -B main HEAD~1
exits "rejects a short sha" 64 .claude/automerge/merge.sh 5 abc123
exits "rejects extra arguments" 64 .claude/automerge/merge.sh 5 "$SHA" --admin

export INTERVAL=0 MAX_POLLS=2
good; exits "production live" 0 .claude/automerge/verify-production.sh 5
good; echo '200 https://example.com/oops' > "$FAKE/curl.out"; exits "production lands on the wrong page" 2 .claude/automerge/verify-production.sh 5
good; echo '500 https://example.com/login' > "$FAKE/curl.out"; exits "production page fails" 2 .claude/automerge/verify-production.sh 5
good; echo 'curl: (47) Maximum (50) redirects followed' > "$FAKE/curl.err"; exits "production redirect loop" 2 .claude/automerge/verify-production.sh 5
good; echo 'curl: (56) CONNECT tunnel failed, response 403' > "$FAKE/curl.err"; exits "production unreachable from here" 4 .claude/automerge/verify-production.sh 5
good; edit status '.statuses[0].state = "failure"'; exits "deployment failed" 1 .claude/automerge/verify-production.sh 5
good; edit status '.statuses = []'; exits "deployment never reported" 3 .claude/automerge/verify-production.sh 5

echo "$((TOTAL - FAILED))/$TOTAL passed"
[ "$FAILED" -eq 0 ]
