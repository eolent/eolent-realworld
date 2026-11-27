#!/usr/bin/env bash
# Builds the Eolent web kit (@eolent/* packages) of the pinned commit (build/eolent-react-ref.txt) into tarballs under .cache/kit. The kit is not on npm yet, so a web project installs it from these files
# (the way build/check-web-template.sh of eolent-dotnet does). Needs node 22 or later and pnpm.
# Usage: build/pack-kit.sh   (EOLENT_REACT_SOURCE: where to clone eolent-react from, default GitHub; a local path is only read)
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cache="$root/.cache"
ref="$(tr -d '[:space:]' < "$root/build/eolent-react-ref.txt")"
[[ "$ref" =~ ^[0-9a-f]{40}$ ]] || { echo "build/eolent-react-ref.txt must hold a 40 character commit."; exit 1; }
if [[ "$(cat "$cache/kit.built" 2>/dev/null || true)" == "$ref" ]]; then echo "The kit $ref is already built in $cache/kit."; exit 0; fi
rm -rf "$cache/eolent-react" "$cache/kit"
mkdir -p "$cache/kit"
git clone -q "${EOLENT_REACT_SOURCE:-https://github.com/eolent/eolent-react.git}" "$cache/eolent-react"
git -C "$cache/eolent-react" checkout -q "$ref"
(cd "$cache/eolent-react" && pnpm install --frozen-lockfile >"$cache/kit-build.log" 2>&1 && pnpm check:packages >>"$cache/kit-build.log" 2>&1) || { tail -n 30 "$cache/kit-build.log"; exit 1; }
cp "$cache/eolent-react/artifacts/"*.tgz "$cache/kit/"
echo "$ref" > "$cache/kit.built"
echo "Kit $ref: $(ls "$cache/kit" | tr '\n' ' ')"
