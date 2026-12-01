#!/usr/bin/env bash
# PUBLISHED MODE (EOLENT_FROM=published, the default). Installs the published Eolent templates and command line tool from nuget.org into .cache, in a .NET template hive and a NuGet cache of their own, so
# nothing of the machine's own dotnet setup is touched, and clones the hub documents for the conformance suite. The packages of an application are restored from nuget.org by its own restore, and the web kit by
# its own `npm install` (the generated package.json lists @eolent/* at the version of the tool): nothing is built here and nothing is handed to the agent as a feed or as tarballs.
# The conformance suite is not in the published tool (its documents are, the suite is not): $EOLENT_CONFORMANCE comes from the hub clone at the pinned commit.
# Usage: build/install-eolent.sh [--version <version>] [--hub <40 character commit>] [--ef <dotnet-ef version>]
#   Without arguments the version is build/eolent-version.txt, the hub commit build/hub-ref.txt and the dotnet-ef version build/dotnet-ef-version.txt (the tool of the Entity Framework Core that the packages use). agent/verify.sh passes the pins that a run recorded.
# HUB_SOURCE: where to clone the hub documents from (default: GitHub).  Writes .cache/eolent-env.sh, which `source` puts the tools on the path.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cache="$root/.cache"
version=""; hubref=""; ef=""
while [[ $# -gt 0 ]]; do
  case "$1" in --version) version="${2:-}"; shift;; --hub) hubref="${2:-}"; shift;; --ef) ef="${2:-}"; shift;; *) >&2 echo "Unknown argument $1."; exit 1;; esac
  shift
done
[[ -n "$version" ]] || version="$(tr -d '[:space:]' < "$root/build/eolent-version.txt")"
[[ -n "$hubref" ]] || hubref="$(tr -d '[:space:]' < "$root/build/hub-ref.txt")"
[[ -n "$ef" ]] || ef="$(tr -d '[:space:]' < "$root/build/dotnet-ef-version.txt")"
[[ "$ef" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { >&2 echo "The dotnet-ef version must look like 10.0.15 (build/dotnet-ef-version.txt or --ef)."; exit 1; }
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]] || { >&2 echo "The version must look like 0.1.0-alpha.1 (build/eolent-version.txt or --version)."; exit 1; }
[[ "$hubref" =~ ^[0-9a-f]{40}$ ]] || { >&2 echo "The hub commit must be 40 characters (build/hub-ref.txt or --hub)."; exit 1; }
if [[ -f "$cache/eolent-env.sh" && "$(cat "$cache/eolent.built" 2>/dev/null || true)" == "published $version $hubref $ef" ]]; then echo "Eolent $version (hub $hubref) is already installed in $cache."; exit 0; fi
rm -rf "$cache/eolent-dotnet" "$cache/hub" "$cache/feed" "$cache/tools" "$cache/home" "$cache/packages" "$cache/kit" "$cache/kit.built" "$cache/eolent.built" "$cache/eolent-env.sh"
mkdir -p "$cache/home" "$cache/tools"
git clone -q "${HUB_SOURCE:-https://github.com/eolent/eolent.git}" "$cache/hub"
git -C "$cache/hub" checkout -q "$hubref"
[[ "$(git -C "$cache/hub" rev-parse HEAD)" == "$hubref" ]] || { >&2 echo "Checked out the hub documents $(git -C "$cache/hub" rev-parse HEAD), not $hubref."; exit 1; }
[[ -d "$cache/hub/conformance" ]] || { >&2 echo "The hub documents $hubref have no conformance folder: published mode needs it, the published tool does not carry the suite."; exit 1; }
echo "eolent/eolent@$hubref" > "$cache/hub/SOURCE.txt"
export DOTNET_CLI_HOME="$cache/home" NUGET_PACKAGES="$cache/packages" DOTNET_NOLOGO=1 DOTNET_CLI_TELEMETRY_OPTOUT=1
# nuget.org times out now and then: each install is tried twice
retry() { "$@" >>"$cache/install.log" 2>&1 || { >&2 echo "retry: $*" >>"$cache/install.log"; "$@" >>"$cache/install.log" 2>&1; }; }
: > "$cache/install.log"
install_all() {
  retry dotnet new install "Eolent.Templates@$version" || return 1
  # from a folder outside the repository: an application's own nuget.config maps sources and does not allow --add-source
  (cd "$(mktemp -d)" && retry dotnet tool install Eolent.Cli --tool-path "$cache/tools" --version "$version" && retry dotnet tool install dotnet-ef --tool-path "$cache/tools" --version "$ef") || return 1
}
install_all || { tail -n 30 "$cache/install.log" >&2; exit 1; }
cat > "$cache/eolent-env.sh" <<ENV
# Source this: the Eolent tools and the isolated .NET hive of this repository (published packages: no feed is added).
export DOTNET_CLI_HOME="$cache/home" NUGET_PACKAGES="$cache/packages" DOTNET_NOLOGO=1 DOTNET_CLI_TELEMETRY_OPTOUT=1
export PATH="$cache/tools:\$PATH"
export EOLENT_FROM=published EOLENT_VERSION="$version" EOLENT_HUB_COMMIT="$hubref" EOLENT_DOTNET_EF="$ef"
ENV
echo "published $version $hubref $ef" > "$cache/eolent.built"
echo "Eolent $version (published, hub documents $hubref) is installed in $cache (dotnet-ef $ef)."
