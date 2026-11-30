#!/usr/bin/env bash
# Tests of the scripts that move an agent's result: resolve_app_dir, seed_work, archive_run and accept.sh, on fixtures (no agent, no Docker).
# Usage: agent/test/harness.test.sh
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.org GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.org

# a harness copy to run the scripts in (they find their root from their own place)
mkdir -p "$tmp/h/agent"
cp -R "$repo/agent/lib" "$repo/agent/stages" "$repo/agent/accept.sh" "$tmp/h/agent/"
mkdir -p "$tmp/h/agent/runs"
git -C "$tmp/h" init -q
# shellcheck disable=SC1091
source "$tmp/h/agent/lib/app-dir.sh"; source "$tmp/h/agent/lib/base.sh"

echo "resolve_app_dir"
mkdir -p "$tmp/other"
[[ "$(APP_DIR="$tmp/other" resolve_app_dir "$tmp/h")" == "$(cd "$tmp/other" && pwd)" ]] || fail "APP_DIR is not used"
(unset APP_DIR; resolve_app_dir "$tmp/h" 2>/dev/null) && fail "without APP_DIR and a sibling the application is found"
mkdir -p "$tmp/eolent-realworld-example-app"
[[ "$(unset APP_DIR; resolve_app_dir "$tmp/h")" == "$(cd "$tmp/eolent-realworld-example-app" && pwd)" ]] || fail "the sibling is not found"
(APP_DIR="$tmp/missing" resolve_app_dir "$tmp/h" 2>/dev/null) && fail "a missing APP_DIR is accepted"

# the application repository the stage runs are seeded from, and a run's work folder
app="$tmp/eolent-realworld-example-app"
mkdir -p "$app/src" "$app/agent" "$app/build" "$app/.github" "$app/obj" "$app/web/node_modules"
echo a > "$app/src/A.cs"; echo x > "$app/agent/x"; echo b > "$app/build/b"; echo c > "$app/.github/c"; echo o > "$app/obj/o"; echo n > "$app/web/node_modules/n"; echo '{}' > "$app/src/packages.lock.json"
printf 'bin/\nobj/\nnode_modules/\n.dev/\n' > "$app/.gitignore"
git -C "$app" init -q -b main; git -C "$app" add -A; git -C "$app" commit -q -m init
echo "seed_work"
mkdir -p "$tmp/seed"; seed_work "$app" "$tmp/seed"
[[ -f "$tmp/seed/src/A.cs" ]] || fail "the application's files are not in the seed"
for gone in agent build .github obj web/node_modules .git src/packages.lock.json; do [[ ! -e "$tmp/seed/$gone" ]] || fail "$gone is in the seed"; done

base="$tmp/base/eolent-realworld-rw9-TEST"
mkdir -p "$base/work/src" "$base/work/bin" "$base/work/obj" "$base/work/site/node_modules"
echo new > "$base/work/src/A.cs"; echo r > "$base/work/RealWorld.slnx"; echo findings > "$base/work/FINDINGS.md"; echo notes > "$base/work/NOTES.md"
mkdir -p "$base/work/.dev"; echo d > "$base/work/.dev/log"; echo b > "$base/work/bin/b"; echo o > "$base/work/obj/o"; echo n > "$base/work/site/node_modules/n"; echo 'foo/' > "$base/work/.gitignore"
run="$tmp/h/agent/runs/rw9-TEST"; mkdir -p "$run"
echo "$base" > "$run/.base"; echo '{ "run": "rw9-TEST", "steps": { "build": "pass" } }' > "$run/verify.json"
echo "archive_run"
archive_run "$run" "$base"
[[ -f "$run/work.tar.gz" && -f "$run/FINDINGS.md" && -f "$run/NOTES.md" ]] || fail "the archive or the reports are missing"
listing="$(tar -tzf "$run/work.tar.gz")"   # not piped into grep -q: grep ends early, tar gets SIGPIPE and pipefail fails the test
grep -qE '/(bin|obj|node_modules|\.dev)(/|$)' <<< "$listing" && fail "build output is in the archive"
grep -q 'work/src/A.cs' <<< "$listing" || fail "the application is not in the archive"

rm -rf "$app/obj" "$app/web"
echo "accept.sh"
APP_DIR="$app" bash "$tmp/h/agent/accept.sh" rw9-TEST >/dev/null
cd "$app"
[[ "$(git branch --show-current)" == stage/rw9 ]] || fail "not on stage/rw9"
[[ "$(cat src/A.cs)" == new ]] || fail "the application's file is not the run's"
for gone in agent bin obj site/node_modules; do [[ ! -e "$gone" ]] || fail "$gone is in the application repository"; done
[[ -f NOTES.md && -f FINDINGS.md && -f RealWorld.slnx ]] || fail "NOTES.md, FINDINGS.md or the solution is missing"
[[ -f build/b && -f .github/c ]] || fail "what the repository keeps of its own was removed"
[[ -s build/oracle-files.txt ]] || fail "no oracle file list"
grep -q 'agent/runs/rw9-TEST ' PROVENANCE.md || fail "no provenance line"
git log -1 --format=%B | grep -q '^Signed-off-by: ' || fail "no sign-off"
[[ "$(cat "$run/ACCEPTED")" == "$(git rev-parse HEAD)" ]] || fail "ACCEPTED is not the commit"
[[ ! -e "$run/.base" ]] || fail ".base was left"
git status --short | grep . && fail "the application repository is not clean"
head="$(git rev-parse HEAD)"

echo "accept.sh again (from the archive: the work folder is gone)"
rm -rf "$base"
APP_DIR="$app" bash "$tmp/h/agent/accept.sh" rw9-TEST >/dev/null
[[ "$(git rev-parse HEAD)" == "$head" ]] || fail "a second accept made another commit"
grep -c 'agent/runs/rw9-TEST ' PROVENANCE.md | grep -qx 1 || fail "the provenance line was written twice"

echo "redaction"
python3 "$repo/agent/test/redact.test.py" >/dev/null || fail "the redaction test failed (run agent/test/redact.test.py)"

echo "ok"
