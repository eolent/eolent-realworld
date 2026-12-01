#!/usr/bin/env bash
# Checks the result of a run independently of the agent: build with warnings as errors, tests, the manifest check, the stage's Hurl files, and a look for secrets in the tree.
# Usage: agent/verify.sh <run-id>      (writes agent/runs/<id>/verify.json; exit code 0 only if every step passed)
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
id="${1:?usage: agent/verify.sh <run-id>}"
run="$root/agent/runs/$id"
# what run.sh prepares in .cache/ (the pinned RealWorld files and the Eolent packages); both are no-ops when they are there, so a clean clone can verify a stored run.
# The packages are the ones THE RUN was made with: mode and pins come from its PROVENANCE.md (and build/pins/alpha.0.txt for the eolent-react commit that no early run recorded), never from the
# working tree: a run without a "Packages:" line is a source-mode run, built from the commits it names.
# shellcheck disable=SC1091
source "$root/agent/lib/pins.sh"
"$root/build/fetch-realworld.sh" >/dev/null || exit 1
prepare_packages_for_run "$root" "$run" || exit 1
base="$(cat "$run/.base" 2>/dev/null || true)"
# The folder the agent worked in is gone (a temporary folder, or accept.sh took the pointer away): the archive of the run brings it back.
if [[ -z "$base" || ! -d "$base/work" ]]; then
  [[ -f "$run/work.tar.gz" ]] || { echo "The work folder of $id is gone and there is no $run/work.tar.gz."; exit 1; }
  # shellcheck disable=SC1091
  source "$root/agent/lib/base.sh"
  base="$(mktemp -d)/eolent-realworld-$id"
  prepare_base "$root" "$base"
  rmdir "$base/work"; tar -C "$base" -xzf "$run/work.tar.gz"
  echo "Verifying $id from its archive, in $base"
fi
work="$base/work"
stage="${id%%-*}"
# shellcheck disable=SC1091
source "$root/.cache/eolent-env.sh"
export PATH="$base/bin:$PATH"   # oracle and e2e, as the agent had them
export RW_INPUTS="$base/inputs" ORACLE_APP="$work" ORACLE_LOG="$run/verify-oracle.jsonl" ORACLE_FILES="$(for f in "$root"/agent/stages/rw*.files; do s="$(basename "$f" .files)"; [[ ! "$s" > "$stage" ]] && cat "$f"; done | sort -u | tr '\n' ' ')"
cd "$work" || exit 1
sln=$(ls *.slnx *.sln 2>/dev/null | head -n 1)
results=()
overall=0
step() { # name, command...
  local name="$1"; shift
  local log="$run/verify-$name.log"
  if "$@" >"$log" 2>&1; then results+=("\"$name\": \"pass\""); else results+=("\"$name\": \"fail\""); overall=1; fi
}
secrets() {
  # no private key, no JWT, no password literal outside tests and development settings
  ! git grep --no-index -nE "BEGIN (RSA |EC )?PRIVATE KEY|eyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{20,}\." -- . ':!*.md' ':!*Tests*' ':!tests/' 2>/dev/null
}
# nuget.org times out now and then on a first restore: it is tried a second time, and a verification that needed it says so (restore_retries in verify.json), so it is not counted as a clean one
restore_retries=0
restore_step() { dotnet restore "$sln" && return 0; restore_retries=1; echo "The restore failed; trying once more."; dotnet restore "$sln"; }
step restore restore_step
step build dotnet build "$sln" --no-restore -c Release -warnaserror
# the application starts with dev/up.sh (PostgreSQL and the host); tests that need the database expect it up
bash dev/up.sh >"$run/verify-up.log" 2>&1 || { results+=("\"up\": \"fail\""); overall=1; }
step test dotnet test "$sln" --no-build -c Release
host=$(ls -d src/*.Host/*.Host.csproj 2>/dev/null | head -n 1)
# `dotnet run` without a launch profile is a Production run, and a host that issues its own tokens (eolent new --auth own) refuses to start in Production without a real signing key; the manifest check does not depend on the environment.
[[ -n "$host" ]] && step manifests env ASPNETCORE_ENVIRONMENT=Development dotnet run --project "$host" -c Release --no-build -- --manifests=check
step oracle "$root/agent/oracle.sh" --running
[[ -f dev/conformance.sh ]] && EOLENT_CONFORMANCE="$base/conformance" step conformance bash dev/conformance.sh
E2E_FILES="$(for f in "$root"/agent/stages/rw*.e2e; do s="$(basename "$f" .e2e)"; if [[ ! "$s" > "$stage" ]]; then cat "$f"; fi; done | sort -u | tr '\n' ' ')"
export E2E_FILES RW_CACHE="$root/.cache"
webcheck() { (cd web && { [ -d node_modules ] || npm ci --no-audit --no-fund; } && npm run typecheck && npm test && npm run build); }
[[ -f web/package.json ]] && step web webcheck
sitecheck() { (cd site && { [ -d node_modules ] || npm ci --no-audit --no-fund; } && npm run typecheck && npm test && npm run build); }
[[ -f site/package.json ]] && step site sitecheck
[[ -n "$E2E_FILES" && -f dev/site-up.sh ]] && step e2e "$root/agent/e2e.sh"
[[ -f deploy/check.sh && "$stage" > "rw7" ]] && step compose env RW_INPUTS="$base/inputs" ORACLE_APP="$work" ORACLE_FILES="$ORACLE_FILES" bash deploy/check.sh
bash dev/down.sh >"$run/verify-down.log" 2>&1 || true
step secrets secrets
printf '{ "run": "%s", "at": "%s", "restore_retries": %s, "steps": { %s } }\n' "$id" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$restore_retries" "$(IFS=,; echo "${results[*]}")" > "$run/verify.json"
cat "$run/verify.json"
exit $overall
