#!/usr/bin/env bash
# Archives the work folder of a run that was made before runs were archived (agent/runs/<id>/work.tar.gz, FINDINGS.md, NOTES.md).
# Usage: agent/archive-run.sh <run-id> [<base folder>]   (the base folder defaults to the one in agent/runs/<id>/.base)
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
id="${1:?usage: agent/archive-run.sh <run-id> [<base folder>]}"
run="$root/agent/runs/$id"
base="${2:-$(cat "$run/.base")}"
[[ -d "$base/work" ]] || { echo "No work folder in $base."; exit 1; }
# shellcheck disable=SC1091
source "$root/agent/lib/base.sh"
archive_run "$run" "$base"
echo "Archived $id: $(du -h "$run/work.tar.gz" | cut -f1)"
