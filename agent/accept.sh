#!/usr/bin/env bash
# Copies the result of a run into this repository (the application at the root, the run under agent/runs/<id>/) on a branch, committed with a sign-off.
# Usage: agent/accept.sh <run-id>      (run agent/verify.sh first; nothing is pushed)
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
id="${1:?usage: agent/accept.sh <run-id>}"
run="$root/agent/runs/$id"; base="$(cat "$run/.base")"; work="$base/work"; stage="${id%%-*}"
[[ -f "$run/verify.json" ]] || { echo "Run agent/verify.sh $id first."; exit 1; }
cd "$root"
git checkout -q -B "stage/$stage"
git config core.ignorecase false   # the agent may rename files by case only; the file system here does not see the difference, git must
rsync -a --delete --exclude /agent --exclude /build --exclude /.cache --exclude /.git --exclude /.github --exclude /.gitignore --exclude /PROVENANCE.md --exclude bin --exclude obj --exclude node_modules "$work/" "$root/"
# the application's own ignore rules join ours
if [[ -f "$work/.gitignore" ]]; then
  while IFS= read -r line; do grep -qxF -- "$line" .gitignore || echo "$line" >> .gitignore; done < "$work/.gitignore"
fi
rm -f "$run/.base"
{
  [[ -f PROVENANCE.md ]] || { echo "# Provenance"; echo; echo "The application in this repository is the output of the recorded agent runs below, and of nothing else. Each run's brief, tool calls, results, oracle history, cost, findings and interventions are under agent/runs/<id>/."; echo; }
} > PROVENANCE.md.new
[[ -f PROVENANCE.md ]] && cat PROVENANCE.md > PROVENANCE.md.new
echo "- $stage: agent/runs/$id (verify: $(grep -o '"[a-z]*": "[a-z]*"' "$run/verify.json" | tr '\n' ' '))" >> PROVENANCE.md.new
mv PROVENANCE.md.new PROVENANCE.md
git add -A
# the oracle files of every stage up to this one are what CI runs
for f in agent/stages/rw*.files; do s="$(basename "$f" .files)"; if [[ ! "$s" > "$stage" ]]; then cat "$f"; fi; done | sort -u > build/oracle-files.txt
git add -A
git commit -q -s -m "$stage: output of agent run $id" -m "The application files are what the run produced, unedited; the run is under agent/runs/$id. See PROVENANCE.md." -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
echo "Committed on branch stage/$stage. Push it and open the pull request."
