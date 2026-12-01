#!/usr/bin/env bash
# SOURCE MODE (EOLENT_FROM=source). Builds the Eolent packages, templates and command line tool of a commit of eolent-dotnet into .cache, in a .NET template hive and a NuGet cache of their own,
# so nothing of the machine's own dotnet setup is touched. The published packages are the default (build/install-eolent.sh); this is for testing code that is not released yet, and for verifying a stored run
# that was made from a build of a commit.
# Usage: build/pack-eolent.sh [--dotnet <40 character commit>] [--hub <40 character commit>] [--ef <dotnet-ef version>]
#   Without arguments the commit is the one in build/eolent-dotnet-ref.txt. agent/verify.sh passes the pins that a stored run recorded. The hub documents are not an independent pin: they are the commit that
#   build/hub-ref.txt of the cloned eolent-dotnet names, so --hub only states what that must be, and the script stops when it is not.
#   The script also stops when the commit it checked out is not the one asked for. Writes .cache/eolent-env.sh, which `source` puts the tools and the feed on the path.
# EOLENT_DOTNET_SOURCE  where to clone eolent-dotnet from (default: GitHub; a local path works and is only read, never built in)
# HUB_SOURCE            where to clone the hub documents from (default: GitHub)
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cache="$root/.cache"
ref=""; want_hub=""; ef=""
while [[ $# -gt 0 ]]; do
  case "$1" in --dotnet) ref="${2:-}"; shift;; --hub) want_hub="${2:-}"; shift;; --ef) ef="${2:-}"; shift;; *) >&2 echo "Unknown argument $1."; exit 1;; esac
  shift
done
[[ -n "$ref" ]] || ref="$(tr -d '[:space:]' < "$root/build/eolent-dotnet-ref.txt")"
[[ "$ref" =~ ^[0-9a-f]{40}$ ]] || { >&2 echo "The eolent-dotnet commit must be 40 characters (build/eolent-dotnet-ref.txt or --dotnet)."; exit 1; }
[[ -n "$ef" ]] || ef="$(tr -d '[:space:]' < "$root/build/dotnet-ef-version.txt")"
[[ "$ef" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { >&2 echo "The dotnet-ef version must look like 10.0.15 (build/dotnet-ef-version.txt or --ef)."; exit 1; }
[[ -z "$want_hub" || "$want_hub" =~ ^[0-9a-f]{40}$ ]] || { >&2 echo "--hub must be a 40 character commit."; exit 1; }
src="$cache/eolent-dotnet"
# .cache/eolent.built: what is built there ("source <dotnet> <hub>" or "published <version> <hub>", see build/install-eolent.sh)
built="$(cat "$cache/eolent.built" 2>/dev/null || true)"
if [[ -f "$cache/eolent-env.sh" && "$built" == "source $ref "* && "$built" == *" $ef" && ( -z "$want_hub" || "$built" == "source $ref $want_hub "* ) ]]; then echo "Eolent $ref is already built in $cache."; exit 0; fi
rm -rf "$src" "$cache/hub" "$cache/feed" "$cache/tools" "$cache/home" "$cache/packages" "$cache/eolent.built" "$cache/eolent-env.sh"
mkdir -p "$cache"
git clone -q "${EOLENT_DOTNET_SOURCE:-https://github.com/eolent/eolent-dotnet.git}" "$src"
git -C "$src" checkout -q "$ref"
[[ "$(git -C "$src" rev-parse HEAD)" == "$ref" ]] || { >&2 echo "Checked out $(git -C "$src" rev-parse HEAD), not $ref."; exit 1; }
hubref="$(tr -d '[:space:]' < "$src/build/hub-ref.txt")"
[[ -z "$want_hub" || "$hubref" == "$want_hub" ]] || { >&2 echo "build/hub-ref.txt of eolent-dotnet $ref names the hub documents $hubref, not $want_hub."; exit 1; }
git clone -q "${HUB_SOURCE:-https://github.com/eolent/eolent.git}" "$cache/hub"
git -C "$cache/hub" checkout -q "$hubref"
[[ "$(git -C "$cache/hub" rev-parse HEAD)" == "$hubref" ]] || { >&2 echo "Checked out the hub documents $(git -C "$cache/hub" rev-parse HEAD), not $hubref."; exit 1; }
git -C "$cache/hub" rev-parse HEAD | sed 's/^/eolent\/eolent@/' > "$cache/hub/SOURCE.txt"
export DOTNET_CLI_HOME="$cache/home" NUGET_PACKAGES="$cache/packages" DOTNET_NOLOGO=1 DOTNET_CLI_TELEMETRY_OPTOUT=1
mkdir -p "$cache/feed" "$cache/home"
version=$(sed -n 's:.*<Version>\(.*\)</Version>.*:\1:p' "$src/Directory.Build.props" | head -n 1)
(cd "$src" && dotnet restore Eolent.sln >/dev/null && dotnet build Eolent.sln --no-restore -c Release -p:EolentHubPath="$cache/hub" >"$cache/pack.log" 2>&1 && dotnet pack Eolent.sln -c Release --no-build -p:EolentHubPath="$cache/hub" -o "$cache/feed" >>"$cache/pack.log" 2>&1) || { tail -n 30 "$cache/pack.log" >&2; exit 1; }
dotnet new install "$src/templates/eolent-saas" "$src/templates/eolent-module" "$src/templates/eolent-web" >/dev/null
# from a folder outside the repository: the application's own nuget.config maps sources and does not allow --add-source
(cd "$(mktemp -d)" && dotnet tool install Eolent.Cli --tool-path "$cache/tools" --add-source "$cache/feed" --version "$version" >/dev/null && dotnet tool install dotnet-ef --tool-path "$cache/tools" --version "$ef" >/dev/null)
cat > "$cache/eolent-env.sh" <<ENV
# Source this: the Eolent tools, the feed and the isolated .NET hive of this repository.
export DOTNET_CLI_HOME="$cache/home" NUGET_PACKAGES="$cache/packages" DOTNET_NOLOGO=1 DOTNET_CLI_TELEMETRY_OPTOUT=1
export RestoreAdditionalProjectSources="$cache/feed"
export PATH="$cache/tools:\$PATH"
export EOLENT_FROM=source EOLENT_VERSION="$version" EOLENT_COMMIT="$ref" EOLENT_HUB_COMMIT="$hubref" EOLENT_DOTNET_EF="$ef"
ENV
echo "source $ref $hubref $ef" > "$cache/eolent.built"
echo "Eolent $version ($ref) is built in $cache."
