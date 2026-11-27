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
python3 "$root/agent/lib/pr_body.py" "$run" > "$run/pr-body.md"
title="$(echo "$stage" | tr a-z A-Z): $(sed -n '1s/^# Stage [A-Za-z0-9]*: //p' "agent/stages/$stage.md") (agent run $id)"
gh pr create --repo eolent/eolent-realworld --base "$base" --head "stage/$stage" --title "$title" --body-file "$run/pr-body.md"
