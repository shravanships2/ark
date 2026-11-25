#!/usr/bin/env bash
# Pushes the current check/... branch and prints the Check workflow's result: flutter analyze errors and
# warnings, test failures, and the screenshots it rendered, brought back into ci/shots/.
# Usage: bash tool/ci_check.sh   (from inside the worktree)
set -euo pipefail
branch=$(git rev-parse --abbrev-ref HEAD)
[[ "$branch" == check/* ]] || { echo "Run this on a check/... branch, not $branch"; exit 1; }
sha=$(git rev-parse HEAD)
git push -q -f origin "$branch" 2>&1 | grep -v "^remote:" || true
api=https://api.github.com/repos/shravanships2/ark
run=""
for _ in $(seq 1 60); do
  run=$(curl -sS "$api/actions/runs?branch=$branch&per_page=10" | python3 -c "
import sys, json
rs = [r for r in json.load(sys.stdin).get('workflow_runs', []) if r['head_sha'] == '$sha' and r['name'] == 'Check']
print(rs[0]['id'] if rs else '')")
  [ -n "$run" ] && break
  sleep 5
done
[ -n "$run" ] || { echo "No Check run started for $sha (did the commit change app/?)"; exit 1; }
while :; do
  st=$(curl -sS "$api/actions/runs/$run" | python3 -c "import sys, json; r = json.load(sys.stdin); print(r['status'], r['conclusion'])")
  [[ "$st" == completed* ]] && break
  sleep 15
done
echo "Check run $run: $st"
for job in $(curl -sS "$api/actions/runs/$run/jobs" | python3 -c "import sys, json; print(' '.join(f\"{j['id']}:{j['name']}:{j['conclusion']}\" for j in json.load(sys.stdin)['jobs']))"); do
  id=${job%%:*}; rest=${job#*:}; name=${rest%%:*}; conclusion=${rest#*:}
  echo "== $name: $conclusion"
  curl -sS -L "$api/actions/jobs/$id/logs" | sed -E 's/^[0-9T:.-]+Z //' |
    grep -E "error •|warning •|issues? found|No issues found|Error: |error: |Some tests failed|All tests passed|\[E\]|FAILED|Expected:|Actual:|Golden|golden|pushed shots|What went wrong|Execution failed|Could not resolve|BUILD FAILED|Built build|error C[0-9]+|error MSB|LINK : |^e: " | grep -v "^\[36;1m" | head -120 || true  # head ends the pipe early; that is not a failure
done
# the screenshots: the branch shots/<branch> holds the pictures of this run
shots="shots/${branch//\//-}"
if git fetch -q origin "$shots" 2>/dev/null; then
  rm -rf ci/shots && mkdir -p ci/shots
  git archive FETCH_HEAD | tar -x -C ci/shots
  echo "== screenshots in ci/shots/ (compare with design/boards/<Board>.png, or python3 tool/compare.py board shot out.png):"
  ls ci/shots/*.png 2>/dev/null | sed 's/^/   /' || echo "   none rendered; see ci/shots/shots.log"
fi
