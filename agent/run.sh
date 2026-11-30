#!/usr/bin/env bash
# Runs the agent for one stage, headless, in a folder of its own, and records the run under agent/runs/<id>/.
# Usage: agent/run.sh <stage> [--model <id>] [--budget <usd>] [--timeout <seconds>]
#   stage    rw1 ... rw9 (agent/stages/<stage>.md and agent/stages/<stage>.files, the Hurl files that decide)
# The client is Claude Code in print mode (CLAUDE_BIN or `claude`); settings of the user, skills and memory are off; the tools are the shell, the file tools and the eolent MCP server.
# The folder the agent works in is ${RW_WORK_BASE:-$TMPDIR}/eolent-realworld-<id>/work; for stage rw2 to rw8 it starts as a copy of the application repository (APP_DIR, else the sibling ../eolent-realworld-example-app, else this repository while the application is still in it).
# After the run the work folder is archived (without build output and dependencies) as agent/runs/<id>/work.tar.gz, with the agent's FINDINGS.md and NOTES.md.
# After the run: agent/verify.sh <id> checks the result independently; agent/accept.sh <id> copies it into the application repository.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
stage="${1:?usage: agent/run.sh <stage>}"; shift
model="${MODEL:-claude-opus-5-5}"; budget="${BUDGET_USD:-60}"; timeout="${TIMEOUT_SECONDS:-7200}"
while [[ $# -gt 0 ]]; do
  case "$1" in --model) model="$2"; shift;; --budget) budget="$2"; shift;; --timeout) timeout="$2"; shift;; esac
  shift
done
claude="${CLAUDE_BIN:-$(command -v claude || true)}"
[[ -x "$claude" ]] || { echo "No Claude Code binary: set CLAUDE_BIN."; exit 1; }
[[ -f "$root/agent/stages/$stage.md" ]] || { echo "No stage $stage."; exit 1; }
"$root/build/fetch-realworld.sh" >/dev/null
# shellcheck disable=SC1091
source "$root/agent/lib/app-dir.sh"; source "$root/agent/lib/base.sh"
"$root/build/pack-eolent.sh" >/dev/null
if [[ -f "$root/build/eolent-react-ref.txt" ]]; then "$root/build/pack-kit.sh" >/dev/null; fi
# shellcheck disable=SC1091
source "$root/.cache/eolent-env.sh"

id="$stage-$(date -u +%Y%m%dT%H%M%SZ)"
run="$root/agent/runs/$id"; raw="$root/agent/raw/$id"
base="${RW_WORK_BASE:-${TMPDIR:-/tmp}}/eolent-realworld-$id"
work="$base/work"; inputs="$base/inputs"
mkdir -p "$run" "$raw"
prepare_base "$root" "$base"

if [[ "$stage" != rw1 && "$stage" != rw9 ]]; then
  app="$(resolve_app_dir "$root")"
  seed_work "$app" "$work"
fi

export PATH="$base/bin:$PATH"
export RW_INPUTS="$inputs" ORACLE_APP="$work" ORACLE_LOG="$run/oracle.jsonl" ORACLE_FILES="$(for f in "$root"/agent/stages/rw*.files; do s="$(basename "$f" .files)"; [[ ! "$s" > "$stage" ]] && cat "$f"; done | sort -u | tr '\n' ' ')"
export E2E_FILES="$(for f in "$root"/agent/stages/rw*.e2e; do s="$(basename "$f" .e2e)"; if [[ ! "$s" > "$stage" ]]; then cat "$f"; fi; done | sort -u | tr '\n' ' ')" RW_CACHE="$root/.cache"
export EOLENT_CONFORMANCE="$base/conformance" EOLENT_KIT="$root/.cache/kit"
export CLAUDE_CODE_DISABLE_AUTO_MEMORY=1 DISABLE_TELEMETRY=1
printf '{ "mcpServers": { "eolent": { "command": "%s", "args": ["mcp"] } } }\n' "$root/.cache/tools/eolent" > "$base/mcp.json"
{ echo "INPUTS: $inputs"; echo "STAGE: $stage"; echo "ORACLE FILES: $ORACLE_FILES"; [[ -n "$E2E_FILES" ]] && echo "E2E FILES: $E2E_FILES"; echo; cat "$root/agent/brief.md"; echo; cat "$root/agent/stages/$stage.md"; } > "$run/prompt.md"

{
  echo "# Provenance of run $id"
  echo
  echo "- Stage: $stage"
  echo "- Started: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "- Client: $("$claude" --version 2>&1 | head -n 1), print mode, settings of the user off (--setting-sources project), skills off, memory off"
  echo "- Model: $model (budget limit $budget USD, wall-clock limit $timeout s)"
  echo "- Eolent: $EOLENT_VERSION, eolent-dotnet commit $EOLENT_COMMIT, hub documents commit $EOLENT_HUB_COMMIT"
  echo "- RealWorld commit: $(cat "$root/build/realworld-ref.txt")"
  echo "- Repository commit the run started from: $(git -C "$root" rev-parse HEAD 2>/dev/null || echo none)"
  echo "- Brief: prompt.md (the brief and the stage text, as given)"
  echo "- Tools offered: Bash, Read, Write, Edit, Glob, Grep, and the MCP server eolent (stdio, eolent mcp, no database tools)"
  echo "- The run's files: transcript.jsonl (redacted), metrics.json, oracle.jsonl (every oracle run), network-audit.json, final-message.md, interventions.md, verify.json (after agent/verify.sh)"
} > "$run/PROVENANCE.md"
echo "None recorded. (A human edit of the application, or a hint to the agent that the brief and Eolent's documents do not hold, is written here with its reason.)" > "$run/interventions.md"
echo "$base" > "$run/.base"

echo "Run $id: working in $work"
python3 "$root/agent/lib/harness.py" drive --raw "$raw" --cwd "$work" --timeout "$timeout" -- \
  "$claude" -p "$(cat "$run/prompt.md")" --model "$model" --output-format stream-json --verbose \
  --mcp-config "$base/mcp.json" --strict-mcp-config --setting-sources project --disable-slash-commands \
  --tools "Bash,Read,Write,Edit,Glob,Grep" --allowedTools "Bash" "Read" "Write" "Edit" "Glob" "Grep" "mcp__eolent" \
  --permission-mode bypassPermissions --add-dir "$inputs" --add-dir "$base/conformance" --add-dir "$root/.cache/kit" --max-budget-usd "$budget" || true
python3 "$root/agent/lib/harness.py" finish --run "$run" --raw "$raw"
archive_run "$run" "$base"
echo "Finished $id. Check it: agent/verify.sh $id   then: agent/accept.sh $id"
