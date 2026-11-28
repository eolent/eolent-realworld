#!/usr/bin/env bash
# Builds the Eolent packages, templates and command line tool of the pinned commit (build/eolent-dotnet-ref.txt) into .cache, in a .NET template hive and a NuGet cache of their own,
# so nothing of the machine's own dotnet setup is touched. Until the packages are on nuget.org this is how an application of your own gets them (docs/getting-started.md of eolent-dotnet).
# Usage: build/pack-eolent.sh   (writes .cache/eolent-env.sh, which `source` puts the tools and the feed on the path)
# EOLENT_DOTNET_SOURCE  where to clone eolent-dotnet from (default: GitHub; a local path works and is only read, never built in)
# HUB_SOURCE            where to clone the hub documents from (default: GitHub)
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cache="$root/.cache"
ref="$(tr -d '[:space:]' < "$root/build/eolent-dotnet-ref.txt")"
[[ "$ref" =~ ^[0-9a-f]{40}$ ]] || { echo "build/eolent-dotnet-ref.txt must hold a 40 character commit."; exit 1; }
src="$cache/eolent-dotnet"
if [[ -f "$cache/eolent-env.sh" && "$(cat "$cache/eolent-dotnet.built" 2>/dev/null || true)" == "$ref" ]]; then echo "Eolent $ref is already built in $cache."; exit 0; fi
rm -rf "$src" "$cache/hub" "$cache/feed" "$cache/tools" "$cache/home" "$cache/packages"
mkdir -p "$cache"
git clone -q "${EOLENT_DOTNET_SOURCE:-https://github.com/eolent/eolent-dotnet.git}" "$src"
git -C "$src" checkout -q "$ref"
hubref="$(tr -d '[:space:]' < "$src/build/hub-ref.txt")"
git clone -q "${HUB_SOURCE:-https://github.com/eolent/eolent.git}" "$cache/hub"
git -C "$cache/hub" checkout -q "$hubref"
git -C "$cache/hub" rev-parse HEAD | sed 's/^/eolent\/eolent@/' > "$cache/hub/SOURCE.txt"
export DOTNET_CLI_HOME="$cache/home" NUGET_PACKAGES="$cache/packages" DOTNET_NOLOGO=1 DOTNET_CLI_TELEMETRY_OPTOUT=1
mkdir -p "$cache/feed" "$cache/home"
version=$(sed -n 's:.*<Version>\(.*\)</Version>.*:\1:p' "$src/Directory.Build.props" | head -n 1)
(cd "$src" && dotnet restore Eolent.sln >/dev/null && dotnet build Eolent.sln --no-restore -c Release -p:EolentHubPath="$cache/hub" >"$cache/pack.log" 2>&1 && dotnet pack Eolent.sln -c Release --no-build -p:EolentHubPath="$cache/hub" -o "$cache/feed" >>"$cache/pack.log" 2>&1) || { tail -n 30 "$cache/pack.log"; exit 1; }
dotnet new install "$src/templates/eolent-saas" "$src/templates/eolent-module" "$src/templates/eolent-web" >/dev/null
# from a folder outside the repository: the application's own nuget.config maps sources and does not allow --add-source
(cd "$(mktemp -d)" && dotnet tool install Eolent.Cli --tool-path "$cache/tools" --add-source "$cache/feed" --version "$version" >/dev/null && dotnet tool install dotnet-ef --tool-path "$cache/tools" >/dev/null)
cat > "$cache/eolent-env.sh" <<ENV
# Source this: the Eolent tools, the feed and the isolated .NET hive of this repository.
export DOTNET_CLI_HOME="$cache/home" NUGET_PACKAGES="$cache/packages" DOTNET_NOLOGO=1 DOTNET_CLI_TELEMETRY_OPTOUT=1
export RestoreAdditionalProjectSources="$cache/feed"
export PATH="$cache/tools:\$PATH"
export EOLENT_VERSION="$version" EOLENT_COMMIT="$ref" EOLENT_HUB_COMMIT="$hubref"
ENV
echo "$ref" > "$cache/eolent-dotnet.built"
echo "Eolent $version ($ref) is built in $cache."
