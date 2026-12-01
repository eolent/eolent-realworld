#!/usr/bin/env bash
# Tests of the scripts that move an agent's result: resolve_app_dir, seed_work, archive_run and accept.sh, on fixtures (no agent, no Docker).
# Usage: agent/test/harness.test.sh
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.org GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.org

# a harness copy to run the scripts in (they find their root from their own place)
mkdir -p "$tmp/h/agent" "$tmp/h/build"
cp -R "$repo/agent/lib" "$repo/agent/stages" "$repo/agent/accept.sh" "$tmp/h/agent/"
cp -R "$repo/build/pins" "$tmp/h/build/"; cp "$repo"/build/*.sh "$repo"/build/*.txt "$tmp/h/build/"
mkdir -p "$tmp/h/agent/runs"
git -C "$tmp/h" init -q
# shellcheck disable=SC1091
source "$tmp/h/agent/lib/app-dir.sh"; source "$tmp/h/agent/lib/base.sh"; source "$tmp/h/agent/lib/pins.sh"; source "$tmp/h/agent/lib/restore.sh"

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

# ---------------------------------------------------------------------------------------------------------------------------------------------------------------
# The Eolent packages of a run: published mode and source mode (agent/lib/pins.sh, build/install-eolent.sh, build/pack-eolent.sh, build/pack-kit.sh)
hex40='^[0-9a-f]{40}$'
echo "pins of the stored runs (the rule: old runs stay as they are)"
n=0
for d in "$repo"/agent/runs/*/; do
  rid="$(basename "$d")"; n=$((n+1))
  pins="$(run_pins "$repo" "${d%/}")" || fail "no pins for the stored run $rid"
  [[ "$(pin_value "$pins" mode)" == source ]] || fail "$rid does not resolve to source mode (a PROVENANCE.md without a Packages line is source)"
  grep -q '^- Packages: ' "$d/PROVENANCE.md" && fail "$rid has a Packages line: stored runs are not edited"
  [[ "$(pin_value "$pins" dotnet)" =~ $hex40 && "$(pin_value "$pins" hub)" =~ $hex40 ]] || fail "$rid: the dotnet or hub pin is not a commit"
  react="$(pin_value "$pins" react)"; [[ "$react" == none || "$react" =~ $hex40 ]] || fail "$rid: the react pin is neither a commit nor none"
  row="$(grep -E "^$rid " "$repo/build/pins/alpha.0.txt")" || fail "$rid has no row in build/pins/alpha.0.txt"
  [[ "$(awk '{print $2}' <<< "$row")" == "$(pin_value "$pins" dotnet)" ]] || fail "$rid: the dotnet column of build/pins/alpha.0.txt is not what PROVENANCE.md records"
  [[ "$(awk '{print $4}' <<< "$row")" == "$(pin_value "$pins" hub)" ]] || fail "$rid: the hub column of build/pins/alpha.0.txt is not what PROVENANCE.md records"
  [[ "$(awk '{print $5}' <<< "$row")" == "$(sed -n 's/^- RealWorld commit: //p' "$d/PROVENANCE.md")" ]] || fail "$rid: the RealWorld column of build/pins/alpha.0.txt is not what PROVENANCE.md records"
  [[ "$react" == "$(awk '{print $3}' <<< "$row")" ]] || fail "$rid: the react pin is not the one of the row"
done
[[ "$(grep -cE '^rw[0-9]-' "$repo/build/pins/alpha.0.txt")" == "$n" ]] || fail "build/pins/alpha.0.txt does not have exactly one row per stored run ($n)"
echo "the react pins of the early runs match the history of the pin file (when the clone has it)"
if [[ "$(git -C "$repo" rev-parse --is-shallow-repository 2>/dev/null)" == false ]]; then
  for pair in "2562d33:9de540ec35fcc9d8aa89868da1cfb0994896b3aa" "9819da4:4d8eb5b9f257812de7a2fbb44488ba96df345e28"; do
    c="${pair%%:*}"; want="${pair##*:}"
    [[ "$(git -C "$repo" show "$c:build/eolent-react-ref.txt" 2>/dev/null | tr -d '[:space:]')" == "$want" ]] || fail "the history of build/eolent-react-ref.txt no longer says $c pinned $want (rewritten?): build/pins/alpha.0.txt documents it"
    grep -q " $want " "$repo/build/pins/alpha.0.txt" || fail "no row of build/pins/alpha.0.txt uses $want"
  done
else echo "  (shallow clone: skipped)"; fi
echo "the working tree's pin files do not change what a stored run resolves to"
rid="$(basename "$(ls -d "$repo"/agent/runs/rw9-*/ | tail -n 1)")"
before="$(run_pins "$repo" "$repo/agent/runs/$rid")"
mkdir -p "$tmp/wt/build/pins"; cp "$repo/build/pins/alpha.0.txt" "$tmp/wt/build/pins/"
for f in eolent-dotnet-ref eolent-react-ref hub-ref; do echo ffffffffffffffffffffffffffffffffffffffff > "$tmp/wt/build/$f.txt"; done
echo 9.9.9 > "$tmp/wt/build/eolent-version.txt"
[[ "$(run_pins "$tmp/wt" "$repo/agent/runs/$rid")" == "$before" ]] || fail "the pins of a stored run follow the working tree"
echo "a run with no pins is refused"
mkdir -p "$tmp/runs/rw5-NOROW"; printf -- '- Eolent: 0.1.0-alpha.0, eolent-dotnet commit %s, hub documents commit %s\n' "$(printf 'a%.0s' {1..40})" "$(printf 'b%.0s' {1..40})" > "$tmp/runs/rw5-NOROW/PROVENANCE.md"
run_pins "$tmp/h" "$tmp/runs/rw5-NOROW" >/dev/null 2>&1 && fail "a run without a react pin and without a row was accepted"
mkdir -p "$tmp/runs/rw5-NOEOLENT"; echo '- Stage: rw5' > "$tmp/runs/rw5-NOEOLENT/PROVENANCE.md"
run_pins "$tmp/h" "$tmp/runs/rw5-NOEOLENT" >/dev/null 2>&1 && fail "a run with no Eolent line was accepted"

echo "pins of new runs"
a40="$(printf 'a%.0s' {1..40})"; b40="$(printf 'b%.0s' {1..40})"; c40="$(printf 'c%.0s' {1..40})"
mkdir -p "$tmp/runs/rw9-SRC" "$tmp/runs/rw9-PUB"
printf -- '- Packages: source\n- Eolent: 0.1.0-alpha.1, eolent-dotnet commit %s, hub documents commit %s, eolent-react commit %s\n' "$a40" "$b40" "$c40" > "$tmp/runs/rw9-SRC/PROVENANCE.md"
printf -- '- Packages: published\n- Eolent: 0.1.0-alpha.1 from nuget.org and npm, hub documents commit %s\n- dotnet-ef: 10.0.15\n' "$b40" > "$tmp/runs/rw9-PUB/PROVENANCE.md"
p="$(run_pins "$tmp/h" "$tmp/runs/rw9-SRC")"
[[ "$(pin_value "$p" mode)" == source && "$(pin_value "$p" dotnet)" == "$a40" && "$(pin_value "$p" hub)" == "$b40" && "$(pin_value "$p" react)" == "$c40" ]] || fail "a new source run's pins are not read from its provenance"
p="$(run_pins "$tmp/h" "$tmp/runs/rw9-PUB")"
[[ "$(pin_value "$p" mode)" == published && "$(pin_value "$p" version)" == 0.1.0-alpha.1 && "$(pin_value "$p" hub)" == "$b40" && "$(pin_value "$p" ef)" == 10.0.15 ]] || fail "a published run's pins are not read from its provenance"

echo "prepare_packages_for_run hands the pins to the scripts as arguments"
fake="$tmp/fake"; mkdir -p "$fake/build/pins"; cp "$repo/build/pins/alpha.0.txt" "$fake/build/pins/"
for s in install-eolent pack-eolent pack-kit; do printf '#!/usr/bin/env bash\necho "%s $*" >> "%s/calls"\n' "$s" "$fake" > "$fake/build/$s.sh"; chmod +x "$fake/build/$s.sh"; done
: > "$fake/calls"
prepare_packages_for_run "$fake" "$repo/agent/runs/$rid" || fail "a stored run could not be prepared"
want_dotnet="$(pin_value "$before" dotnet)"; want_hub="$(pin_value "$before" hub)"; want_react="$(pin_value "$before" react)"
grep -qx "pack-eolent --dotnet $want_dotnet --hub $want_hub" "$fake/calls" || fail "pack-eolent.sh did not get the run's dotnet and hub pins: $(cat "$fake/calls")"
grep -qx "pack-kit --react $want_react" "$fake/calls" || fail "pack-kit.sh did not get the run's react pin"
grep -q install-eolent "$fake/calls" && fail "a stored (source) run was prepared with the published install"
: > "$fake/calls"; first="$(ls -d "$repo"/agent/runs/rw1-*/ | head -n 1)"
prepare_packages_for_run "$fake" "${first%/}" || fail "a run without a web kit could not be prepared"
grep -q pack-kit "$fake/calls" && fail "a run with no web kit built the kit"
: > "$fake/calls"; prepare_packages_for_run "$fake" "$tmp/runs/rw9-PUB" || fail "a published run could not be prepared"
grep -qx "install-eolent --version 0.1.0-alpha.1 --hub $b40 --ef 10.0.15" "$fake/calls" || fail "install-eolent.sh did not get the run's version and hub pin: $(cat "$fake/calls")"
: > "$fake/calls"; prepare_packages_for_run "$fake" "$tmp/runs/rw5-NOROW" 2>/dev/null && fail "a run without pins was prepared"
[[ ! -s "$fake/calls" ]] || fail "something was built for a run without pins"
: > "$fake/calls"; (EOLENT_FROM=source prepare_packages "$fake") && grep -qx "pack-eolent " "$fake/calls" || fail "EOLENT_FROM=source does not build from source"
: > "$fake/calls"; (unset EOLENT_FROM; prepare_packages "$fake") && grep -qx "install-eolent " "$fake/calls" || fail "the default is not the published install"
(EOLENT_FROM=other prepare_packages "$fake" 2>/dev/null) && fail "an unknown EOLENT_FROM was accepted"

echo "a published run without a dotnet-ef version is refused"
mkdir -p "$tmp/runs/rw9-PUBNOEF"; grep -v dotnet-ef "$tmp/runs/rw9-PUB/PROVENANCE.md" > "$tmp/runs/rw9-PUBNOEF/PROVENANCE.md"
run_pins "$tmp/h" "$tmp/runs/rw9-PUBNOEF" >/dev/null 2>&1 && fail "a published run without dotnet-ef was accepted"

echo "the pack scripts stop on a commit that is not the one asked for (fixture repositories, no build)"
fx="$tmp/fx"; mkdir -p "$fx/bin" "$fx/hub/conformance" "$fx/dotnet/build" "$fx/react"
git -C "$fx/hub" init -q -b main; echo c > "$fx/hub/conformance/x"; git -C "$fx/hub" add -A; git -C "$fx/hub" commit -q -m hub; hubsha="$(git -C "$fx/hub" rev-parse HEAD)"
git -C "$fx/dotnet" init -q -b main; echo "$hubsha" > "$fx/dotnet/build/hub-ref.txt"; echo '<Project><PropertyGroup><Version>9.9.9</Version></PropertyGroup></Project>' > "$fx/dotnet/Directory.Build.props"
git -C "$fx/dotnet" add -A; git -C "$fx/dotnet" commit -q -m dotnet; dotsha="$(git -C "$fx/dotnet" rev-parse HEAD)"
git -C "$fx/react" init -q -b main; echo r > "$fx/react/r"; git -C "$fx/react" add -A; git -C "$fx/react" commit -q -m react; reasha="$(git -C "$fx/react" rev-parse HEAD)"
# dotnet and pnpm stand-ins: they note that the build was reached and fail, so nothing is built
for t in dotnet pnpm; do printf '#!/usr/bin/env bash\necho "$0 $*" >> "%s/reached"\nexit 1\n' "$fx" > "$fx/bin/$t"; chmod +x "$fx/bin/$t"; done
other40="$(printf 'e%.0s' {1..40})"
export EOLENT_DOTNET_SOURCE="$fx/dotnet" HUB_SOURCE="$fx/hub" EOLENT_REACT_SOURCE="$fx/react"
packs() { PATH="$fx/bin:$PATH" bash "$tmp/h/build/$1" "${@:2}" >"$fx/out" 2>&1; }
rm -rf "$tmp/h/.cache"; rm -f "$fx/reached"
packs pack-eolent.sh --dotnet "$other40" && fail "pack-eolent.sh built a commit that does not exist"
[[ ! -e "$fx/reached" ]] || fail "pack-eolent.sh got to the build with a commit that does not exist"
rm -f "$fx/reached"; packs pack-eolent.sh --dotnet "$dotsha" --hub "$other40" && fail "pack-eolent.sh accepted a hub commit that eolent-dotnet does not name"
err="$(PATH="$fx/bin:$PATH" bash "$tmp/h/build/pack-eolent.sh" --dotnet "$dotsha" --hub "$other40" 2>&1 >/dev/null || true)"   # stdout discarded, as the callers do
grep -q "names the hub documents" <<< "$err" || fail "the reason is not on stderr (callers discard stdout)"
grep -q "names the hub documents" "$fx/out" || fail "no message about the hub commit: $(cat "$fx/out")"
[[ ! -e "$fx/reached" ]] || fail "pack-eolent.sh got to the build with the wrong hub commit"
packs pack-eolent.sh --dotnet "abc" && fail "a short commit was accepted"
rm -f "$fx/reached"; packs pack-eolent.sh --dotnet "$dotsha" --hub "$hubsha" || true
[[ -e "$fx/reached" ]] || fail "pack-eolent.sh did not reach the build with the right pins: $(cat "$fx/out")"
rm -f "$fx/reached"; echo "$dotsha" > "$tmp/h/build/eolent-dotnet-ref.txt"; packs pack-eolent.sh || true
[[ -e "$fx/reached" ]] || fail "pack-eolent.sh does not use build/eolent-dotnet-ref.txt without arguments: $(cat "$fx/out")"
rm -f "$fx/reached"; packs pack-kit.sh --react "$other40" && fail "pack-kit.sh built a commit that does not exist"
[[ ! -e "$fx/reached" ]] || fail "pack-kit.sh got to the build with a commit that does not exist"
rm -f "$fx/reached"; packs pack-kit.sh --react "$reasha" || true
[[ -e "$fx/reached" ]] || fail "pack-kit.sh did not reach the build with the right pin: $(cat "$fx/out")"

echo "install-eolent.sh (published mode, stand-in dotnet)"
printf '#!/usr/bin/env bash\nexit 0\n' > "$fx/bin/dotnet"; chmod +x "$fx/bin/dotnet"
rm -rf "$tmp/h/.cache"
PATH="$fx/bin:$PATH" bash "$tmp/h/build/install-eolent.sh" --version 0.1.0-alpha.1 --hub "$hubsha" >/dev/null || fail "install-eolent.sh failed on fixtures"
grep -q 'EOLENT_FROM=published' "$tmp/h/.cache/eolent-env.sh" || fail "the environment does not say published"
grep -q 'RestoreAdditionalProjectSources' "$tmp/h/.cache/eolent-env.sh" && fail "published mode adds a feed to the restore"
[[ -d "$tmp/h/.cache/hub/conformance" ]] || fail "published mode has no conformance suite after the install"
[[ "$(cat "$tmp/h/.cache/eolent.built")" == "published 0.1.0-alpha.1 $hubsha $(tr -d '[:space:]' < "$repo/build/dotnet-ef-version.txt")" ]] || fail "the marker is wrong"
PATH="$fx/bin:$PATH" bash "$tmp/h/build/install-eolent.sh" --version 0.1.0-alpha.1 --hub "$hubsha" | grep -q 'already installed' || fail "a second install is not a no-op"
PATH="$fx/bin:$PATH" bash "$tmp/h/build/install-eolent.sh" --version 0.1.0-alpha.1 --hub "$other40" >/dev/null 2>&1 && fail "install-eolent.sh accepted a hub commit that does not exist"
rm -rf "$tmp/h/.cache"; rm -rf "$fx/hub/conformance"; git -C "$fx/hub" add -A; git -C "$fx/hub" commit -q -m noconf; nocf="$(git -C "$fx/hub" rev-parse HEAD)"
err="$(PATH="$fx/bin:$PATH" bash "$tmp/h/build/install-eolent.sh" --version 0.1.0-alpha.1 --hub "$nocf" 2>&1 >/dev/null || true)"
grep -q "no conformance folder" <<< "$err" || fail "published mode accepted hub documents without the conformance suite, or did not say why on stderr"
unset EOLENT_DOTNET_SOURCE HUB_SOURCE EOLENT_REACT_SOURCE

echo "restore_with_retry (stand-in dotnet that fails the first restore)"
rb="$tmp/restorebin"; mkdir -p "$rb"
printf '#!/usr/bin/env bash\necho "$*" >> "%s/restore.calls"\nn=$(wc -l < "%s/restore.calls")\n[[ "$n" -ge "${FAIL_UNTIL:-2}" ]]\n' "$rb" "$rb" > "$rb/dotnet"; chmod +x "$rb/dotnet"
: > "$rb/restore.calls"; restore_retries=0
(PATH="$rb:$PATH" FAIL_UNTIL=1 restore_with_retry x.slnx >/dev/null) || fail "a restore that works the first time failed"
[[ "$(wc -l < "$rb/restore.calls" | tr -d ' ')" == 1 ]] || fail "a restore that works was tried twice"
: > "$rb/restore.calls"; PATH="$rb:$PATH" FAIL_UNTIL=2 restore_with_retry x.slnx >/dev/null || fail "a restore that works on the second try failed"
[[ "$restore_retries" == 1 ]] || fail "restore_retries is $restore_retries after a retried restore"
[[ "$(wc -l < "$rb/restore.calls" | tr -d ' ')" == 2 ]] || fail "the restore was not tried exactly twice"
: > "$rb/restore.calls"; restore_retries=0; PATH="$rb:$PATH" FAIL_UNTIL=9 restore_with_retry x.slnx >/dev/null && fail "a restore that fails twice passed"
[[ "$restore_retries" == 1 && "$(wc -l < "$rb/restore.calls" | tr -d ' ')" == 2 ]] || fail "a restore that fails twice was not tried exactly twice with restore_retries 1"
grep -q 'step restore restore_with_retry' "$repo/agent/verify.sh" || fail "verify.sh does not use restore_with_retry"
grep -q '"restore_retries": %s' "$repo/agent/verify.sh" || fail "verify.sh does not write restore_retries to verify.json"

echo "report marks the mode and a retried restore"
mkdir -p "$tmp/h/agent/runs/rw9-20990101T000000Z"
cp "$tmp/runs/rw9-PUB/PROVENANCE.md" "$tmp/h/agent/runs/rw9-20990101T000000Z/"
echo '{ "run": "x", "restore_retries": 1, "steps": { "restore": "pass", "build": "pass" } }' > "$tmp/h/agent/runs/rw9-20990101T000000Z/verify.json"
mkdir -p "$tmp/h/agent/runs/rw9-20990102T000000Z"; cp "$tmp/runs/rw9-PUB/PROVENANCE.md" "$tmp/h/agent/runs/rw9-20990102T000000Z/"
echo '{ "run": "y", "restore_retries": 1, "steps": { "restore": "fail" } }' > "$tmp/h/agent/runs/rw9-20990102T000000Z/verify.json"
rep="$(python3 "$tmp/h/agent/lib/report.py")"
grep -q '| Packages |' <<< "$rep" || fail "the report has no Packages column"
grep -qE 'rw9-20990101T000000Z \| published .*all pass \(restore retried\)' <<< "$rep" || fail "the report does not mark a published run with a retried restore: $rep"
grep -qE 'rw9-20990102T000000Z \| published .*failed: restore \(restore retried, the retry failed too\)' <<< "$rep" || fail "the report does not say that the retry failed too: $rep"
rm -rf "$tmp/h/agent/runs/rw9-20990101T000000Z" "$tmp/h/agent/runs/rw9-20990102T000000Z"

echo "redaction"
python3 "$repo/agent/test/redact.test.py" >/dev/null || fail "the redaction test failed (run agent/test/redact.test.py)"

echo "ok"
