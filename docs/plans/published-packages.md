# Plan: move the harness and the application to the published Eolent packages

Status (2026-12-01): step 1 is done (`eolent-realworld-example-app` #2 merged: no source change was needed). Step 2 is built in the pull request that changes this line; where it differs from the text below, the difference is listed under "What step 2 did differently". Steps 3 to 5 are not done.

## Problem

> **Status (2026-12-02).** This plan was written for `0.1.0-alpha.1`; every `0.1.0-alpha.1` below describes the pin at the time of the plan. `0.1.0-alpha.2` was published on 2026-12-02 (it fixes the template package: `Dockerfile` and `Caddyfile` were packed as folders), and a generated web project pins `@eolent/*` to the version of the tool, so new runs start from it: `build/eolent-version.txt` holds `0.1.0-alpha.2` after this change, and the source-mode pins (`build/eolent-dotnet-ref.txt`, `build/eolent-react-ref.txt`) are the `v0.1.0-alpha.2` tag commits of the two repositories (`33cb40e`, `88667cc`), so both modes run the same code. What the move rests on, each checkable outside this repository:
>
> - the [`0.1.0-alpha.2` section of the `eolent-dotnet` CHANGELOG](https://github.com/eolent/eolent-dotnet/blob/v0.1.0-alpha.2/CHANGELOG.md) (tag `v0.1.0-alpha.2`, commit `33cb40e`), read for breaking changes before this pin moved: read it yourself, the verdict is not repeated here;
> - [`build/hub-ref.txt` at that tag](https://github.com/eolent/eolent-dotnet/blob/v0.1.0-alpha.2/build/hub-ref.txt), the same hub commit `c507ba4` as here;
> - the example application's move to alpha.2, with what was checked by hand and what was left to CI, is [eolent-realworld-example-app#3](https://github.com/eolent/eolent-realworld-example-app/pull/3) (open when this note was written).
>
> Where the steps stand: step 1 (the application on published packages) merged as example-app#2; step 2 (the harness) merged as #20; step 3 has its probe run done (one run, on alpha.1) and its three baseline runs open, they start only on the user's yes; steps 4 and 5 are open. The stored runs keep the pins they recorded.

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
3. **The application moves by a bump and the changes it forces, logged as such.** It is not rebuilt. The version bump and the removal of the feed are mechanical; whatever the `alpha.1` changelog makes necessary in the source is not, and is made by hand, kept minimal and listed. None of it is the agent's work or an intervention in a run: `PROVENANCE.md` of the application gets a line saying the packages were switched from the committed `alpha.0` feed to the published `alpha.1` by hand on this date, and `NOTES.md` lists each source change that the switch needed and why.
4. **Pins are versions, with the tag commits kept for source mode, and the old pins are not lost.**
   - `build/eolent-version.txt` holds `0.1.0-alpha.1`. `build/eolent-dotnet-ref.txt`, `build/eolent-react-ref.txt` and the hub pin move to the commits of the tags `v0.1.0-alpha.1` and are read only by source mode: `eolent-dotnet` `042b0a16787bec40d8b12876e925e6006e407c04`, `eolent-react` `403658da1a4b645e58e093813c487b578625a15c` (both resolved from the tags on 2026-12-01 with the GitHub API) and the hub documents `c507ba4e9aafdd26dfbfdea5711af946bc3c92d4` (what `build/hub-ref.txt` of `eolent-dotnet` holds at the tag).
   - The pins that the stored runs used move to `build/pins/alpha.0.txt` in the same pull request, before the pin files change, as **one row per run**: run id, `eolent-dotnet`, `eolent-react`, hub, RealWorld. The `eolent-react` column is not recorded by any run, so it is **derived from the history of `build/eolent-react-ref.txt` and each run's start time**, and the file says so at its top: `rw1` to `rw4` (2026-11-27, 18:47 to 19:47 UTC) have no web kit, the file did not exist yet, so `none`; `rw5` to `rw8` and the three baseline runs `rw9-20261127T225115Z`, `rw9-20261128T000024Z`, `rw9-20261128T010101Z` used `9de540e…` (pinned 2026-11-27 20:05 UTC, before `rw5` started; this is the commit before the fix of `eolent-react` #79); the three rerun runs `rw9-20261128T190235Z`, `rw9-20261128T201246Z`, `rw9-20261128T211924Z` used `4d8eb5b…` (pinned 2026-11-28 18:58 UTC, before the first of them started; the pin the rerun note names). `eolent-dotnet` is `70ce249…` for the first eleven rows and `a07c68b…` for the rerun three, hub `c25765a…` and RealWorld `4248dbe…` for all, as each `PROVENANCE.md` records. Both react commits were resolved on GitHub on 2026-12-01.
   - `verify.sh` takes the pins of a stored run from **that run's own `PROVENANCE.md`** (`eolent-dotnet` and hub commits) and from its row of `build/pins/alpha.0.txt` (`eolent-react`, which no run records), never from the working-tree pin files, and **hands them to the pack scripts as arguments**: `build/pack-eolent.sh --dotnet <commit> --hub <commit>` and `build/pack-kit.sh --react <commit>`; without arguments the scripts read the pin files, as source mode does today. The hub commit is not independent: `pack-eolent.sh` reads it from `build/hub-ref.txt` of the cloned `eolent-dotnet` at the pinned commit, so with `--hub` it checks that this value equals the argument and stops if not. Both scripts stop when the commit they checked out differs from the argument. A row whose `eolent-react` column is `none` makes `verify.sh` skip the kit (those runs have no web step); a run with no row in the file fails with a message, it is never verified against the working-tree pins. From the first new run on, `PROVENANCE.md` records every pin of the mode it ran in, `eolent-react` included.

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
- The **hub documents and the conformance suite**: decided. The published `Eolent.Cli` carries the hub's `docs/` and `spec/` documents (its project file copies exactly those, checked on the `0.1.0-alpha.1` package on 2026-12-01) and **not** the conformance suite. So in published mode `$EOLENT_CONFORMANCE` still comes from a clone of the hub repository at `c507ba4…` (the commit `build/hub-ref.txt` of `eolent-dotnet` names at the tag; `build/hub-ref.txt` of this repository holds it), and only the hub clone remains of what `pack-eolent.sh` built. The harness test fails if published mode has no hub pin or if `.cache/hub/conformance` is missing after the install script. If a later release ships the suite, this bullet is revised in the pull request that stops cloning the hub.
- Stage texts: replace the sentence in `rw5.md`, `rw9.md` (and `make_rw9.py`) that says the kit is not on npm and that `$EOLENT_KIT` holds tarballs to installed with `npm install`. The web template of `0.1.0-alpha.1` was read for this plan: its `package.json` lists every `@eolent/*` dependency as `EOLENT_VERSION`, which the template replaces with the version of the tool that generated the project, so `npm install` in `web/` resolves them from npm and no `npm pkg set "dependencies.@eolent/<name>=file:..."` is needed. The wording is still settled when step 2 is built, by running `eolent web add` from the installed tool and reading what it writes, and **nothing else** in the stage texts changes: the brief and the other sentences are what the baseline measures. `agent/test/harness.test.sh` follows.
- `PROVENANCE.md` of a run records `Packages: published` or `Packages: source` and every pin of that mode: the versions for published; for source, the `eolent-dotnet`, `eolent-react` and hub commits. **The 14 stored runs have no `Packages:` line, and none is added to them: a `PROVENANCE.md` without the line means source mode**, because source was the only mode that existed when they were made. It also records `Restore retries: <n>` for new runs; the harness test accepts a run without that line (all 14 stored runs lack it) and reads it as 0 retries recorded. `verify.sh` retries the first restore once (see the risk on nuget.org timeouts); a run or a verification that needed the retry shows the count in its `verify.json` and in the report's table, and counts as a run with a retry, not as a clean one.
- `build/eolent-feed/` is deleted from the working tree (its history stays; `scan_history.py` stops special-casing the folder only after the last commit that holds it is behind it, so keep the special case until then). `agent-build.yml` defaults to published and keeps the optional secrets for source mode. `agent/README.md` (the "Pins" paragraph and the sentence about private repositories) is brought up to date.
- Check the **network audit** (`network-audit.json`): the run now legitimately reaches nuget.org and registry.npmjs.org for the Eolent packages as well as for their dependencies; the audit must still flag anything else, and the allow-list is not widened for any other host.
- Done when: `agent/test/harness.test.sh` passes in both modes; the test also **checks the rule "old runs stay as they are"**: for every stored run under `agent/runs/` it reads the mode and the pins from that run's `PROVENANCE.md` (no `Packages:` line means source; `build/pins/alpha.0.txt` for the `eolent-react` commit) and fails if a stored run does not resolve to source mode, if a pin is missing, or if the pins `verify.sh` would use differ from those, so a change of the default or of the working-tree pin files cannot silently change how a stored run is verified (it does not rebuild fourteen runs; the scripts' own refusal is covered with fixture repositories, as `harness.test.sh` does for the other scripts: it builds from a fixture whose checked-out commit is not the argument, and from one whose hub pin differs from `--hub`, and expects both to stop); and a clean clone runs `agent/verify.sh` on a stored run with no private access.

### 3. The new baseline (runs, costs money)

A probe first, then the three runs of the earlier baselines, so a broken setup costs one run and not three.

- Probe: one full run from an empty folder (`agent/run.sh rw9`), about 25 USD and an hour. Stop and fix the setup if it fails before the first oracle run for a reason that is the harness's and not Eolent's.
- Then `agent/replay.sh 3`. The earlier baselines to compare with: 27.17 / 26.34 / 26.75 USD, 66 / 57 / 63 min, 235 / 240 / 212 turns (three runs of 2026-11-28) and 23.53 / 26.24 / 25.23 USD, 67 / 63 / 59 min, 228 / 220 / 219 turns (the rerun of 2026-11-29), all on `claude-opus-5-5`.
- **What the comparison is, and is not.** It is a before-and-after comparison, not a controlled test. Between the old baselines and the new runs several things change together: the package version (`alpha.0` at a pinned commit, then `alpha.1`), how the packages arrive (a local feed and tarballs, then nuget.org and npm), the sentence in the rw5 and rw9 stage texts, the install commands the agent needs, and possibly the network audit. A change in cost, time, turns or findings cannot be attributed to the release alone, and the report says so. What is expected to differ: no time spent on the feed and on the `kit/` folder, a new install path to learn, and nuget.org and npm latency; anything else is a result to explain, not to assume.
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
| D4 | A **control run** in source mode with the `alpha.0` pins and the old stage text, to attribute a difference to the release? One run is about 25 USD and an hour; one run is a sample, not a baseline, so it narrows the question and does not settle it. | No: the old baselines already are six control runs of that setup; run it only if the new numbers differ from them by more than their own spread and the cause matters. |

## Risks

- **The application may not build on `alpha.1` without code changes** (the CHANGELOG lists breaking changes since the commit it was built on). The bump is the cheapest way to learn this; the cost is that a hand edit enters the application's history. It is bounded by the rule above: minimal, listed in `NOTES.md`, a line in `PROVENANCE.md`.
- **nuget.org timeouts.** The getting-started page of `eolent-dotnet` says the first restore may time out on some packages and that a restore must exit 0. `verify.sh` already checks the exit code; the harness must not turn a flaky first restore into a failed run (retry the restore step once, and record that it did).
- **The published web template and the old stage text may disagree** (for example if `eolent web add` already installs from npm, the sentence is simply wrong; if it still expects tarballs, it is a finding for `eolent-react`). Step 2 reads the template before the text is written.
- **Two modes double the paths to test.** Both modes run in `harness.test.sh`; the second mode is not allowed to rot.

## Outside this plan

The README of `eolent-react` was brought up to date for the alpha by pull requests of that repository that are already merged; nothing here depends on it. Whether the tutorial of `eolent-dotnet` still describes the kit as unpublished is checked in step 2, when the stage text is written.

## What step 2 did differently

- **The restore retry is recorded in `verify.json` (`restore_retries`), not in `PROVENANCE.md`.** A run's `PROVENANCE.md` is written when the run starts, before any verification, and re-verifying a stored run must not edit it. `report.py` marks a run whose verification needed the retry as "restore retried".
- **The network audit needed no change:** `ALLOWED_HOSTS` in `agent/lib/harness.py` already lists nuget.org, registry.npmjs.org and npmjs.com (the agent's own restore and install reach them), and nothing was added.
- **The conformance suite stays on the hub clone in published mode, and the install stops if the hub documents have no `conformance` folder** (the published tool carries the hub's `docs/` and `spec/` only).
- **Source mode tells the agent about the tarballs in the prompt, not in the stage texts.** The stage texts now describe the published install; a source-mode run gets a short section appended to `prompt.md` that says the kit is tarballs in `$EOLENT_KIT`, so the prompt of every run still says exactly what the agent was told.
- **Pins live in one place for the stored runs:** `build/pins/alpha.0.txt` (one row per run). `agent/lib/pins.sh` resolves a run's mode and pins; `PROVENANCE.md` of a new run records `Packages: published|source` and every pin.

