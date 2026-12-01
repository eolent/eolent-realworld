#!/usr/bin/env bash
# SOURCE MODE (EOLENT_FROM=source). Builds the Eolent web kit (@eolent/* packages) of a commit of eolent-react into tarballs under .cache/kit, for a web project that must use code that is not released.
# The published kit is on npm and needs none of this. Needs node 22 or later and pnpm.
# Usage: build/pack-kit.sh [--react <40 character commit>]   (EOLENT_REACT_SOURCE: where to clone eolent-react from, default GitHub; a local path is only read)
#   Without the argument the commit is the one in build/eolent-react-ref.txt; agent/verify.sh passes the pin of a stored run. The script stops when the commit it checked out is not the one asked for.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cache="$root/.cache"
ref=""
while [[ $# -gt 0 ]]; do
  case "$1" in --react) ref="${2:-}"; shift;; *) >&2 echo "Unknown argument $1."; exit 1;; esac
  shift
done
[[ -n "$ref" || -f "$root/build/eolent-react-ref.txt" ]] || { >&2 echo "Source mode needs the eolent-react commit: build/eolent-react-ref.txt is missing (or pass --react)."; exit 1; }
[[ -n "$ref" ]] || ref="$(tr -d '[:space:]' < "$root/build/eolent-react-ref.txt")"
[[ "$ref" =~ ^[0-9a-f]{40}$ ]] || { >&2 echo "The eolent-react commit must be 40 characters (build/eolent-react-ref.txt or --react)."; exit 1; }
if [[ "$(cat "$cache/kit.built" 2>/dev/null || true)" == "$ref" ]] && compgen -G "$cache/kit/*.tgz" >/dev/null; then echo "The kit $ref is already built in $cache/kit."; exit 0; fi
rm -rf "$cache/eolent-react" "$cache/kit"
mkdir -p "$cache/kit"
git clone -q "${EOLENT_REACT_SOURCE:-https://github.com/eolent/eolent-react.git}" "$cache/eolent-react"
git -C "$cache/eolent-react" checkout -q "$ref"
[[ "$(git -C "$cache/eolent-react" rev-parse HEAD)" == "$ref" ]] || { >&2 echo "Checked out $(git -C "$cache/eolent-react" rev-parse HEAD), not $ref."; exit 1; }
(cd "$cache/eolent-react" && pnpm install --frozen-lockfile >"$cache/kit-build.log" 2>&1 && pnpm check:packages >>"$cache/kit-build.log" 2>&1) || { tail -n 30 "$cache/kit-build.log" >&2; exit 1; }
cp "$cache/eolent-react/artifacts/"*.tgz "$cache/kit/"
echo "$ref" > "$cache/kit.built"
echo "Kit $ref: $(ls "$cache/kit" | tr '\n' ' ')"
