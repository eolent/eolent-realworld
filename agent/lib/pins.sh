#!/usr/bin/env bash
# Sourced by run.sh and verify.sh (and tested by agent/test/harness.test.sh). The Eolent packages of a run: which mode made them, which pins, and how to get the same ones back.
#
# Two modes. EOLENT_FROM=published (the default) installs the published tool and templates from nuget.org (build/install-eolent.sh); the agent's application restores its packages from nuget.org and
# npm itself. EOLENT_FROM=source builds the packages from commits of eolent-dotnet and eolent-react (build/pack-eolent.sh, build/pack-kit.sh), for code that is not released.
#
# A stored run's PROVENANCE.md says which:
#   - "- Packages: published" or "- Packages: source". NO such line means source: that was the only mode when the 14 first runs were made, and their files are never edited.
#   - "- Eolent: <version>, eolent-dotnet commit <sha>, hub documents commit <sha>[, eolent-react commit <sha>]"   (source), and "- dotnet-ef: <version>" (runs made after the pin; the 14 first have none: the pin file's version is used)
#   - "- Eolent: <version> from nuget.org and npm, hub documents commit <sha>", "- dotnet-ef: <version>"          (published)
# No run before the switch recorded the eolent-react commit; build/pins/alpha.0.txt has one row per such run, with the commit derived from the history of the pin file. A run with neither
# is refused: it is never verified against the pins of the working tree; the one exception is dotnet-ef: the 14 first runs recorded no version of it (and which version the agent had is not known), so a rebuild of one takes the version of build/dotnet-ef-version.txt; verify.sh never calls dotnet-ef, so this cannot change a verification result.

# run_pins <root> <run folder>: prints mode=, version=, dotnet=, react=, hub= lines (react=none when the run had no web kit); returns 1 with a message on stderr when a pin is missing.
run_pins() {
  local root="$1" run="$2" prov="$2/PROVENANCE.md" id mode version dotnet="" react="" hub line row ef
  id="$(basename "$run")"
  [[ -f "$prov" ]] || { echo "No $prov: the pins of $id are unknown." >&2; return 1; }
  mode="$(sed -nE 's/^- Packages: (published|source)[[:space:]]*$/\1/p' "$prov" | head -n 1)"
  [[ -n "$mode" ]] || mode=source
  line="$(grep -m1 '^- Eolent: ' "$prov" || true)"
  [[ -n "$line" ]] || { echo "$prov has no '- Eolent:' line." >&2; return 1; }
  version="$(sed -E 's/^- Eolent: ([^ ,]+).*/\1/' <<< "$line")"
  hub="$(sed -nE 's/.*hub documents commit ([0-9a-f]{40}).*/\1/p' <<< "$line")"
  [[ -n "$hub" ]] || { echo "$prov records no hub documents commit." >&2; return 1; }
  if [[ "$mode" == source ]]; then
    dotnet="$(sed -nE 's/.*eolent-dotnet commit ([0-9a-f]{40}).*/\1/p' <<< "$line")"
    [[ -n "$dotnet" ]] || { echo "$prov records no eolent-dotnet commit." >&2; return 1; }
    react="$(sed -nE 's/.*eolent-react commit ([0-9a-f]{40}|none).*/\1/p' <<< "$line")"
    if [[ -z "$react" ]]; then
      row="$(grep -E "^$id " "$root/build/pins/alpha.0.txt" 2>/dev/null | head -n 1 || true)"
      [[ -n "$row" ]] || { echo "$id records no eolent-react commit and has no row in build/pins/alpha.0.txt: it is not verified against the pins of the working tree." >&2; return 1; }
      react="$(awk '{print $3}' <<< "$row")"
    fi
  fi
  ef="$(sed -nE 's/^- dotnet-ef: ([0-9.]+).*/\1/p' "$prov" | head -n 1)"
  if [[ "$mode" == published && -z "$ef" ]]; then echo "$prov records no dotnet-ef version." >&2; return 1; fi
  printf 'mode=%s\nversion=%s\ndotnet=%s\nreact=%s\nhub=%s\nef=%s\n' "$mode" "$version" "$dotnet" "$react" "$hub" "$ef"
}

# pin_value <pins text> <key>
pin_value() { sed -n "s/^$2=//p" <<< "$1" | head -n 1; }

# prepare_packages_for_run <root> <run folder>: makes .cache hold what the stored run was made with (exit 1 when it cannot).
prepare_packages_for_run() {
  local root="$1" run="$2" pins mode
  pins="$(run_pins "$root" "$run")" || return 1
  mode="$(pin_value "$pins" mode)"
  if [[ "$mode" == published ]]; then
    "$root/build/install-eolent.sh" --version "$(pin_value "$pins" version)" --hub "$(pin_value "$pins" hub)" --ef "$(pin_value "$pins" ef)" >/dev/null || return 1
  else
    local ef; ef="$(pin_value "$pins" ef)"
    "$root/build/pack-eolent.sh" --dotnet "$(pin_value "$pins" dotnet)" --hub "$(pin_value "$pins" hub)" ${ef:+--ef "$ef"} >/dev/null || return 1
    [[ "$(pin_value "$pins" react)" == none ]] || "$root/build/pack-kit.sh" --react "$(pin_value "$pins" react)" >/dev/null || return 1
  fi
}

# prepare_packages <root>: for a new run: the mode of EOLENT_FROM (default published) with the pins of the working tree.
prepare_packages() {
  local root="$1" from="${EOLENT_FROM:-published}"
  case "$from" in
    published) "$root/build/install-eolent.sh" >/dev/null || return 1;;
    source) "$root/build/pack-eolent.sh" >/dev/null || return 1; "$root/build/pack-kit.sh" >/dev/null || return 1;;
    *) echo "EOLENT_FROM is $from; it must be published or source." >&2; return 1;;
  esac
}
