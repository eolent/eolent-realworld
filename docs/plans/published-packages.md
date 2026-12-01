# Plan: move the harness and the application to the published Eolent packages

Status (2026-12-01): proposed. Nothing in this plan is built; the pull request that adds this file is the plan only.

## Problem

`eolent-dotnet` and `eolent-react` published `0.1.0-alpha.1` on 2026-12-01 (the `Eolent.*` packages, `Eolent.Templates` and the `eolent` tool on nuget.org; `@eolent/*` on npm). Everything in the two RealWorld repositories was made while the packages were not published, and still says so:

| Where | What is stale |
|---|---|
| Harness: `build/eolent-dotnet-ref.txt`, `build/eolent-react-ref.txt`, `build/pack-eolent.sh`, `build/pack-kit.sh`, `agent/run.sh`, `agent/verify.sh` | The packages are built from pinned commits (the pins of the accepted runs: `eolent-dotnet` `a07c68b`, `eolent-react` `4d8eb5b`, the hub documents `c25765a`; the RealWorld files `4248dbe` do not change) into `.cache/` and handed to the agent as a local feed and as tarballs (`EOLENT_KIT`). |
| Harness: `agent/stages/rw5.md`, `agent/stages/rw9.md` (and `agent/lib/make_rw9.py`, which writes rw9) | "the kit packages are not on npm yet: the folder `$EOLENT_KIT` holds their tarballs". This is text **the agent reads**, so it is part of the experiment. |
| Harness: `agent/README.md`, comments in the pack scripts and `agent-build.yml`, `build/eolent-feed/` | "built from this commit until they are on nuget.org"; the committed `alpha.0` feed; optional secrets for private clones. |
| Application: `Directory.Packages.props` (`EolentVersion` `0.1.0-alpha.0`), `nuget.config` (the `eolent-local` source mapped to `.nuget-feed/`), `.nuget-feed/` (22 packages), `web/kit/` and `site/kit/` (tarballs, referenced as `file:kit/...` in `web/package.json` and `site/package.json`), the three Dockerfiles, `README.md`, `NOTICE`, `site/THIRD-PARTY.md`, `NOTES.md` | The application cannot be restored without its committed feed and tarballs. The split plan names exactly this as the blocker for making the application public. |

What is **not** stale, and must not be touched: the six full runs and eight stage runs under `agent/runs/`, `FINDINGS.md`, `agent/REPORT.md`, `agent/RERUN-2026-11-29.md` and `agent/accepted-runs.md`. They are the evidence of an agent that worked from pinned builds of `alpha.0`, and their `PROVENANCE.md` files say so. Rewriting them to say "published" would make the evidence false.

## Decision

1. **Published is the default for everything new.** The harness installs a version from nuget.org and npm; the application depends on those versions. Building from a pinned commit stays as a second mode of the harness (`EOLENT_FROM=source`), because the rerun cycle of this project is "find a gap, fix it in Eolent, run again before the next release", and that needs unreleased code.
2. **Old runs stay as they are; the change is a new baseline.** The experiment changes (the agent no longer gets a feed and tarballs, and it no longer reads "not on npm yet"), so a run against the published packages is a new baseline next to the old one, not an edit of it. The report says in its first lines which runs predate the release.
3. **The application moves by a mechanical bump, logged as such.** It is not rebuilt. A version bump and the removal of the feed are not the agent's work and not an intervention in a run: `PROVENANCE.md` of the application gets a line saying the packages were switched from the committed `alpha.0` feed to the published `alpha.1` by hand on this date, and `NOTES.md` lists each source change that the switch needed.
4. **Pins are versions, with the tag commits kept for source mode.** `build/eolent-version.txt` holds `0.1.0-alpha.1`; `build/eolent-dotnet-ref.txt` and `build/eolent-react-ref.txt` move to the commits of the tags `v0.1.0-alpha.1` (`042b0a1`, `403658d`) and are used only by source mode.

## Steps

Each step is one pull request unless it says otherwise; this is the order.

### 1. The application: depend on the published packages (`eolent-realworld-example-app`)

- `EolentVersion` to `0.1.0-alpha.1`; `nuget.config` keeps nuget.org only (no `eolent-local`, no source mapping that names it); delete `.nuget-feed/`.
- `web/package.json` and `site/package.json`: `@eolent/*` from npm at `0.1.0-alpha.1` instead of `file:kit/...`; delete `web/kit/` and `site/kit/`; regenerate `package-lock.json` and every `packages.lock.json` from the published packages (their content hashes are now stable, which is what the locked restore in Docker needs).
- The three Dockerfiles stop picking out `.nuget-feed/` and `kit/`; `README.md` (the folder table), `NOTICE`, `site/THIRD-PARTY.md` and `NOTES.md` say "from nuget.org and npm".
- **Read the `0.1.0-alpha.1` entry of the `eolent-dotnet` CHANGELOG** (its "Breaking changes" section) against the code before running anything: it records changes made after the commit the application was built on, and the application must be checked against each. A change the application needs is made by hand, kept minimal, and listed in `NOTES.md`.
- Done when: a clean clone restores with no feed and no tarballs; the application's CI is green (build with warnings as errors, tests, architecture tests, `--manifests=check`, `oracle`, `e2e`); `docker compose` of `deploy/` builds from a clean clone.

### 2. The harness: install published packages, keep source mode (this repository)

- `build/eolent-version.txt` (new). `build/install-eolent.sh` (new) installs the templates (`dotnet new install Eolent.Templates@<version>`), the tool (`dotnet tool install Eolent.Cli --version <version>` and `dotnet-ef`) into `.cache/` in the same isolated hive and NuGet cache as today, writes `.cache/eolent-env.sh` with `EOLENT_FROM=published` and the version, and does **not** set `RestoreAdditionalProjectSources`. `build/pack-eolent.sh` and `build/pack-kit.sh` stay and write `EOLENT_FROM=source`. `run.sh` and `verify.sh` pick the mode from `EOLENT_FROM` (default `published`); in published mode `EOLENT_KIT` is not exported.
- The **hub documents and the conformance suite**: `$EOLENT_CONFORMANCE` comes from a clone of the hub repository at the commit that `build/hub-ref.txt` of `eolent-dotnet` names. Whether the published `Eolent.Cli` (which ships the hub documents) also ships the conformance suite is not known; if it does not, the clone stays in published mode too and `build/hub-ref.txt` is taken from the tag commit. Decide this when building, and say which in `agent/README.md`.
- Stage texts: rewrite the sentence in `rw5.md`, `rw9.md` (and `make_rw9.py`) so that the kit comes from npm (`eolent web add` installs it; no tarballs, no `npm pkg set`). Check the current web template of `0.1.0-alpha.1` for what it already does before choosing the words, and change nothing else in the stage texts: the brief and the other sentences are what the baseline measures. `agent/test/harness.test.sh` and `build/`-related tests follow.
- `PROVENANCE.md` of a run records the mode and, for published, the versions; for source, the commits as now.
- `build/eolent-feed/` is deleted from the working tree (its history stays; `scan_history.py` stops special-casing the folder only after the last commit that holds it is behind it, so keep the special case until then). `agent-build.yml` defaults to published and keeps the optional secrets for source mode. `agent/README.md` (the "Pins" paragraph and the sentence about private repositories) is brought up to date.
- Check the **network audit** (`network-audit.json`): the run now legitimately reaches nuget.org and registry.npmjs.org for the Eolent packages as well as for their dependencies; the audit must still flag anything else, and the allow-list is not widened for any other host.
- Done when: `agent/test/harness.test.sh` passes in both modes; `agent/verify.sh <old run>` still verifies a stored `alpha.0` run (it must pick source mode from the run's own provenance, not from the new default); a clean clone runs `agent/verify.sh` on a stored run with no private access.

### 3. The new baseline (runs, costs money)

A probe first, then the three runs of the earlier baselines, so a broken setup costs one run and not three.

- Probe: one full run from an empty folder (`agent/run.sh rw9`), about 25 USD and an hour. Stop and fix the setup if it fails before the first oracle run for a reason that is the harness's and not Eolent's.
- Then `agent/replay.sh 3`. The earlier baselines to compare with: 27.17 / 26.34 / 26.75 USD, 66 / 57 / 63 min, 235 / 240 / 212 turns (three runs of 2026-11-28) and 23.53 / 26.24 / 25.23 USD, 67 / 63 / 59 min, 228 / 220 / 219 turns (the rerun of 2026-11-29), all on `claude-opus-5-5`.
- What to look for: the findings that came from "not published" (the feed and the missing `.nuget-feed`, the tarball install of the kit and the `kit/` folder the web Dockerfile expects) should be gone from `FINDINGS.md`; what the agent does instead for the install is the first thing the published documents are tested on. Every repeated new finding becomes an issue in the repository that owns it, as before (plans say what was found, not where private repositories are).
- **The money and the hour are the user's call**: the probe and the three runs are started only on a yes from the user.

### 4. Record it (this repository, strategy repository)

- `agent/RERUN-2026-12-xx.md` with the numbers next to the two earlier ones; `agent/accepted-runs.md` gets the new accepted run; the top of `agent/REPORT.md` says which runs predate the release and why they are kept.
- The strategy repository's plan for this work gets its status line.

### 5. What the baseline does to the application (decision, after step 3)

The new accepted run is an application built from the published packages, which the existing application is not. Two ways, and the choice waits for the numbers:

- **Keep the bumped application** (step 1) as the public example, and the new run as evidence only. Cheapest; the application's provenance has one hand-made line, written down.
- **Promote the new run's output** as the application, as a new `stage/` history on top. The provenance is clean ("the output of recorded runs and of nothing else"), at the price of a review of a different application.

## Decisions for the user

| # | Question | Recommendation |
|---|---|---|
| D1 | Is published the default mode of the harness? | Yes; source mode stays for testing unreleased fixes. |
| D2 | Bump the existing application by hand (step 1), or wait for the new run and promote it (step 5)? | Bump now: it removes the public-readiness blocker today and costs one pull request; decide on promotion with the numbers. |
| D3 | Spend on the probe and the three runs (about 100 USD and four hours of wall clock in total)? | A probe first; the three runs only if the probe works. |

## Risks

- **The application may not build on `alpha.1` without code changes** (the CHANGELOG lists breaking changes since the commit it was built on). The bump is the cheapest way to learn this; the cost is that a hand edit enters the application's history. It is bounded by the rule above: minimal, listed in `NOTES.md`, a line in `PROVENANCE.md`.
- **nuget.org timeouts.** The getting-started page of `eolent-dotnet` says the first restore may time out on some packages and that a restore must exit 0. `verify.sh` already checks the exit code; the harness must not turn a flaky first restore into a failed run (retry the restore step once, and record that it did).
- **The published web template and the old stage text may disagree** (for example if `eolent web add` already installs from npm, the sentence is simply wrong; if it still expects tarballs, it is a finding for `eolent-react`). Step 2 reads the template before the text is written.
- **Two modes double the paths to test.** Both modes run in `harness.test.sh`; the second mode is not allowed to rot.

## Outside this plan

The README of `eolent-react` was brought up to date for the alpha by pull requests of that repository that are already merged; nothing here depends on it. Whether the tutorial of `eolent-dotnet` still describes the kit as unpublished is checked in step 2, when the stage text is written.
