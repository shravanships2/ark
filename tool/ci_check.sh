#!/usr/bin/env bash
# Pushes the current check/... branch and prints the Check workflow's result: flutter analyze errors and
# warnings, and test failures. Usage: bash tool/ci_check.sh   (from inside the worktree)
set -euo pipefail
branch=$(git rev-parse --abbrev-ref HEAD)
[[ "$branch" == check/* ]] || { echo "Run this on a check/... branch, not $branch"; exit 1; }
sha=$(git rev-parse HEAD)
git push -q -f origin "$branch"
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
job=$(curl -sS "$api/actions/runs/$run/jobs" | python3 -c "import sys, json; print(json.load(sys.stdin)['jobs'][0]['id'])")
curl -sS -L "$api/actions/jobs/$job/logs" | sed -E 's/^[0-9T:.-]+Z //' |
  grep -E "error •|warning •|issues? found|No issues found|Error: |error: |Some tests failed|All tests passed|\[E\]|FAILED|Expected:|Actual:" | head -200
