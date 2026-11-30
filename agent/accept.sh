#!/usr/bin/env bash
# Copies the result of a verified run into the application repository (APP_DIR, else the sibling ../eolent-realworld-example-app, else this
# repository while the application is still in it), on a branch stage/<stage>, committed with a sign-off. The run's evidence stays here under
# agent/runs/<id>/: the agent's FINDINGS.md and NOTES.md, the archive of the work folder, and ACCEPTED (the commit the application got).
# Usage: agent/accept.sh <run-id>      (run agent/verify.sh first; nothing is pushed)
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
id="${1:?usage: agent/accept.sh <run-id>}"
run="$root/agent/runs/$id"; stage="${id%%-*}"
# shellcheck disable=SC1091
source "$root/agent/lib/app-dir.sh"; source "$root/agent/lib/base.sh"
[[ -f "$run/verify.json" ]] || { echo "Run agent/verify.sh $id first."; exit 1; }
base="$(cat "$run/.base" 2>/dev/null || true)"
if [[ -z "$base" || ! -d "$base/work" ]]; then
  [[ -f "$run/work.tar.gz" ]] || { echo "The work folder of $id is gone and there is no $run/work.tar.gz."; exit 1; }
  base="$(mktemp -d)"; tar -C "$base" -xzf "$run/work.tar.gz"
fi
work="$base/work"
app="$(resolve_app_dir "$root")"
# the harness keeps its own copy of the agent's reports with the run
for f in FINDINGS.md NOTES.md; do [[ -f "$work/$f" && ! -f "$run/$f" ]] && cp "$work/$f" "$run/$f"; done
cd "$app"
git checkout -q -B "stage/$stage"
git config core.ignorecase false   # the agent may rename files by case only; the file system here does not see the difference, git must
if [[ "$app" == "$root" ]]; then
  # the application is still in this repository: the harness's own files stay
  rsync -a --delete --exclude /agent --exclude /build --exclude /.cache --exclude /.git --exclude /.github --exclude /.gitignore --exclude /PROVENANCE.md --exclude bin --exclude obj --exclude node_modules "$work/" "$app/"
else
  # a repository of its own: only the application is in it (the agent's FINDINGS.md and NOTES.md are part of its output and the guides refer to them); what the repository keeps of its own is left alone
  rsync -a --delete --exclude /build --exclude /.github --exclude /.git --exclude /.gitignore --exclude /PROVENANCE.md --exclude bin --exclude obj --exclude node_modules --exclude .cache "$work/" "$app/"
fi
# the application's own ignore rules join the repository's
touch "$app/.gitignore"
if [[ -f "$work/.gitignore" ]]; then
  while IFS= read -r line; do grep -qxF -- "$line" "$app/.gitignore" || echo "$line" >> "$app/.gitignore"; done < "$work/.gitignore"
fi
rm -f "$run/.base"
{
  [[ -f PROVENANCE.md ]] || { echo "# Provenance"; echo; echo "The application in this repository is the output of the recorded agent runs below, and of nothing else. Each run's brief, tool calls, results, oracle history, cost, findings and interventions are under agent/runs/<id>/ of the harness repository."; echo; }
} > PROVENANCE.md.new
[[ -f PROVENANCE.md ]] && cat PROVENANCE.md > PROVENANCE.md.new
grep -qF -- "agent/runs/$id " PROVENANCE.md.new || echo "- $stage: agent/runs/$id (verify: $(grep -o '"[a-z]*": "[a-z]*"' "$run/verify.json" | tr '\n' ' '))" >> PROVENANCE.md.new
mv PROVENANCE.md.new PROVENANCE.md
git add -A
# the oracle files of every stage up to this one are what the application's CI runs
mkdir -p build
for f in "$root"/agent/stages/rw*.files; do s="$(basename "$f" .files)"; if [[ ! "$s" > "$stage" ]]; then cat "$f"; fi; done | sort -u > build/oracle-files.txt
git add -A
if git diff --cached --quiet; then
  echo "Nothing new to commit: $app already has this run."
else
  git commit -q -s -m "$stage: output of agent run $id" -m "The application files are what the run produced, unedited; the run is under agent/runs/$id. See PROVENANCE.md." -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
fi
git rev-parse HEAD > "$run/ACCEPTED"
echo "Committed on branch stage/$stage in $app ($(cat "$run/ACCEPTED" | cut -c1-10)). Push it and open the pull request."
