#!/usr/bin/env bash
# Runs the agent for one stage, headless, in a folder of its own, and records the run under agent/runs/<id>/.
# Usage: agent/run.sh <stage> [--model <id>] [--budget <usd>] [--timeout <seconds>]
#   stage    rw1 ... rw9 (agent/stages/<stage>.md and agent/stages/<stage>.files, the Hurl files that decide)
# The client is Claude Code in print mode (CLAUDE_BIN or `claude`); settings of the user, skills and memory are off; the tools are the shell, the file tools and the eolent MCP server.
# The folder the agent works in is ${RW_WORK_BASE:-$TMPDIR}/eolent-realworld-<id>/work; for stage rw2 to rw8 it starts as a copy of the application repository (APP_DIR, else the sibling ../eolent-realworld-example-app).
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
source "$root/agent/lib/app-dir.sh"; source "$root/agent/lib/base.sh"; source "$root/agent/lib/pins.sh"
# EOLENT_FROM=published (default): the published tool and templates from nuget.org, the packages of the application from nuget.org and npm; EOLENT_FROM=source: built from the commits of build/*-ref.txt
prepare_packages "$root" || exit 1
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
export EOLENT_CONFORMANCE="$base/conformance"
# the kit tarballs exist only in source mode; published, the kit comes from npm
kit_args=()
if [[ "$EOLENT_FROM" == source ]]; then export EOLENT_KIT="$root/.cache/kit"; kit_args=(--add-dir "$EOLENT_KIT"); fi
export CLAUDE_CODE_DISABLE_AUTO_MEMORY=1 DISABLE_TELEMETRY=1
printf '{ "mcpServers": { "eolent": { "command": "%s", "args": ["mcp"] } } }\n' "$root/.cache/tools/eolent" > "$base/mcp.json"
{ echo "INPUTS: $inputs"; echo "STAGE: $stage"; echo "ORACLE FILES: $ORACLE_FILES"; [[ -n "$E2E_FILES" ]] && echo "E2E FILES: $E2E_FILES"; echo; cat "$root/agent/brief.md"; echo; cat "$root/agent/stages/$stage.md"
  if [[ "$EOLENT_FROM" == source ]]; then
    printf '\n## Packages from source (this run only)\n\n**This section overrides the sentences above that say the kit comes from npm.** The Eolent packages of this run are built from commits and are not the published ones. The NuGet packages come from a local feed that is already on the restore path (`RestoreAdditionalProjectSources`). The kit packages (`@eolent/*`) are not taken from npm: the folder `$EOLENT_KIT` holds their tarballs; in the web project and in `site/` install them with `npm pkg set "dependencies.@eolent/<name>=file:<tarball>"` instead of from npm.\n'
  fi
} > "$run/prompt.md"

{
  echo "# Provenance of run $id"
  echo
  echo "- Stage: $stage"
  echo "- Started: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "- Client: $("$claude" --version 2>&1 | head -n 1), print mode, settings of the user off (--setting-sources project), skills off, memory off"
  echo "- Model: $model (budget limit $budget USD, wall-clock limit $timeout s)"
  echo "- Packages: $EOLENT_FROM"
  if [[ "$EOLENT_FROM" == source ]]; then
    echo "- Eolent: $EOLENT_VERSION, eolent-dotnet commit $EOLENT_COMMIT, hub documents commit $EOLENT_HUB_COMMIT, eolent-react commit $(tr -d '[:space:]' < "$root/.cache/kit.built" 2>/dev/null || echo none)"
    echo "- dotnet-ef: $EOLENT_DOTNET_EF"
    echo "- Kit: tarballs of that commit (\$EOLENT_KIT), as the section 'Packages from source' of prompt.md says; the stage text's sentence about npm is overridden"
  else
    echo "- Eolent: $EOLENT_VERSION from nuget.org and npm, hub documents commit $EOLENT_HUB_COMMIT"
    echo "- dotnet-ef: $EOLENT_DOTNET_EF"
    echo "- Kit: from npm"
  fi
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
  --permission-mode bypassPermissions --add-dir "$inputs" --add-dir "$base/conformance" ${kit_args[@]+"${kit_args[@]}"} --max-budget-usd "$budget" || true
python3 "$root/agent/lib/harness.py" finish --run "$run" --raw "$raw"
archive_run "$run" "$base"
echo "Finished $id. Check it: agent/verify.sh $id   then: agent/accept.sh $id"
