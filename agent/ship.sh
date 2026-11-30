#!/usr/bin/env bash
# Verifies a run, accepts it on its stage branch of the application repository, pushes the branch and opens the pull request there (base: the branch of the stage before while that is open, else main);
# when the application is in a repository of its own, a second pull request here carries the run's evidence (agent/runs/<id>/).
# Usage: agent/ship.sh <run-id> [base-branch]
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
id="${1:?usage: agent/ship.sh <run-id>}"; stage="${id%%-*}"; run="$root/agent/runs/$id"
# shellcheck disable=SC1091
source "$root/agent/lib/app-dir.sh"
cd "$root"
agent/verify.sh "$id" || { echo "Verification failed: see $run/verify-*.log"; exit 1; }
base="${2:-main}"
app="$(resolve_app_dir "$root")"
agent/accept.sh "$id"
python3 "$root/agent/lib/pr_body.py" "$run" > "$run/pr-body.md"
title="$(echo "$stage" | tr a-z A-Z): $(sed -n '1s/^# Stage [A-Za-z0-9]*: //p' "agent/stages/$stage.md") (agent run $id)"
if [[ "$app" == "$root" ]]; then
  git push -q -u origin "stage/$stage"
  gh pr create --repo eolent/eolent-realworld --base "$base" --head "stage/$stage" --title "$title" --body-file "$run/pr-body.md"
else
  app_repo="$(git -C "$app" remote get-url origin | sed -E 's#^(git@github.com:|https://github.com/)##; s#\.git$##')"
  git -C "$app" push -q -u origin "stage/$stage"
  gh pr create --repo "$app_repo" --base "$base" --head "stage/$stage" --title "$title" --body-file "$run/pr-body.md"
  # the evidence of the run, in the harness repository
  git checkout -q -B "run/$id"
  git add "agent/runs/$id"
  git commit -q -s -m "Evidence of agent run $id" -m "The application it produced is $(cut -c1-10 "$run/ACCEPTED") on stage/$stage of $app_repo." -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
  git push -q -u origin "run/$id"
  gh pr create --repo eolent/eolent-realworld --base main --head "run/$id" --title "Evidence of agent run $id" --body "The run's transcript, oracle history, verify logs, archive of the work folder and the agent's findings and notes. The application is $(cut -c1-10 "$run/ACCEPTED") on \`stage/$stage\` of $app_repo."
fi
