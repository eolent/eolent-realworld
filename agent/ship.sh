#!/usr/bin/env bash
# Verifies a run, accepts it on its stage branch, pushes the branch and opens the pull request (base: the branch of the stage before while that is open, else main).
# Usage: agent/ship.sh <run-id> [base-branch]
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
id="${1:?usage: agent/ship.sh <run-id>}"; stage="${id%%-*}"; run="$root/agent/runs/$id"
cd "$root"
agent/verify.sh "$id" || { echo "Verification failed: see $run/verify-*.log"; exit 1; }
base="${2:-main}"
agent/accept.sh "$id"
git push -q -u origin "stage/$stage"
metrics="$(python3 - "$run/metrics.json" <<'PY'
import json,sys
m=json.load(open(sys.argv[1]))
print(f"{m['cost_usd']:.2f} USD, {round(m['wall_seconds']/60)} min, {m['turns']} turns, {m['model']}")
PY
)"
gh pr create --repo eolent/eolent-realworld --base "$base" --head "stage/$stage" --title "${stage^^}: $(sed -n '1s/^# Stage [A-Za-z0-9]*: //p' agent/stages/$stage.md) (agent run $id)" --body "$(cat <<EOF
An agent stage of the RealWorld plan. The application files are what run \`$id\` produced, unedited; the brief, the transcript (redacted), the oracle history, cost ($metrics), findings and interventions are under \`agent/runs/$id/\`. Read the transcript as well as the diff.

\`agent/verify.sh\` (independent of the agent) passed: restore, build with warnings as errors, tests, \`--manifests=check\`, every Hurl file accepted so far, a look for secrets.

The agent's final message is \`agent/runs/$id/final-message.md\`; its findings are \`FINDINGS.md\`.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
EOF
)"
