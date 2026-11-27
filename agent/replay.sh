#!/usr/bin/env bash
# Repeats the full run (stage rw9) from an empty folder N times (default 3), verifies each, and writes agent/REPORT.md. Costs money: the report of the stage runs says how much one run costs.
# Usage: agent/replay.sh [N]
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
n="${1:-3}"
for i in $(seq 1 "$n"); do
  out=$("$root/agent/run.sh" rw9 2>&1); echo "$out" | tail -n 3
  id=$(echo "$out" | sed -n 's/^Finished \(rw9-[0-9TZ]*\)\..*/\1/p' | tail -n 1)
  [[ -n "$id" ]] && "$root/agent/verify.sh" "$id" >/dev/null 2>&1
done
python3 "$root/agent/lib/report.py" >/dev/null
echo "agent/REPORT.md written"
