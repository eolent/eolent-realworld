# Plan: separate the agent harness from the application it produced

Status (2026-11-30): steps 0 to 5 are done (the evidence is kept, the scripts take `APP_DIR`, the application repository exists and its CI is green, the application is removed from this repository, both sides were checked from clean clones, the strategy repository names both). Step 6 is built in the pull request that changes this line: (a) done (redaction of the account name, a re-redaction tool and a test), (b) done (no token and no private repository named), (c) done (the feed is Apache-2.0 builds; `LICENSE` added), (d) done 2026-11-30: the scan found the account name in the earlier commits of eleven transcripts; the history of `main` was rewritten with `git filter-repo --replace-text` (79 commits, hashes changed, the final tree is identical to the one before, the scan is clean over the whole history and the archives) and force-pushed; the old commits stay reachable on GitHub through the `refs/pull/*` of the 17 merged pull requests, so before the repository is made public either GitHub support removes those refs or the public repository is a new one pushed from this history (decided at that point), (e) waits for the harness to be public. The steps are separate pull requests.

## Problem

This repository holds three different things in one tree:

1. **The input to the agent**: the brief (`agent/brief.md`), the stage texts and their Hurl and Playwright file lists (`agent/stages/`), the pins of the RealWorld files and of the Eolent packages (`build/*-ref.txt`), and the committed Eolent feed (`build/eolent-feed/`). The agent of a full run starts from an empty folder plus these inputs.
2. **The harness and the evidence**: the scripts that run, verify, accept and report (`agent/*.sh`, `agent/lib/`), and what each run leaves (`agent/runs/<id>/`: transcript, oracle history, verify logs, metrics, final message), and the reports (`agent/REPORT.md`, `agent/RERUN-2026-11-29.md`).
3. **The output**: the application the agent built, at the root (`src/`, `site/`, `web/`, `deploy/`, `dev/`, `tests/`, the solution and the guides), as accepted stage by stage on `stage/rwN` branches.

The mixing has one real reason. A stage run (rw2 to rw8) does not start from an empty folder: `agent/run.sh` copies the application at the root into the run's folder, so each stage builds on the accepted output of the one before. The full runs (rw9, and `agent/replay.sh`, which is what the baseline and the rerun used) start empty and do not use the root application at all.

The mixing costs more than it gives:

- **The root looks hand-written.** A reader of the repository sees a RealWorld application and a folder called `agent`; nothing at the top says which is the experiment and which is the product.
- **The product cannot be published as it is.** A RealWorld implementation is a repository of its own that holds the application (the RealWorld guide asks for a README, a way to run it locally, at least one test and open Issues). This repository also holds transcripts that name the operating-system user, scripts that name private repositories and a read token, and 29 MB of run evidence.
- **The root application is not the latest result.** The three rerun applications exist only in temporary folders, and the root still holds the stage-by-stage build of 2026-11-27.
- **Part of the evidence is not kept.** `FINDINGS.md` and `NOTES.md`, which each agent writes into its folder, are copied to the repository only for the accepted run (at the root, where they look like the application's own documents). For the six full runs recorded in the report they exist only in the temporary folders of the machine that ran them, and `verify.sh` can no longer re-verify a run once `accept.sh` has removed its `.base` pointer or the operating system has cleaned the folder.
- **CI mixes the two.** `ci.yml` builds and tests the application (the product's CI); `agent-build.yml` runs the agent (the experiment's workflow).

## Decision

Two repositories, with one direction of dependency: the harness produces, the application receives.

| | Harness (this repository, keeps its name) | Application (new) |
|---|---|---|
| Name | `eolent/eolent-realworld` | `eolent/eolent-realworld-example-app` (RealWorld's own convention: `<framework>-realworld-example-app`) |
| What it is | the experiment: inputs, scripts, evidence, reports | the product: RealWorld on Eolent, as built by the agent |
| Visibility | private now; **will most probably become public** (decided 2026-11-29), so step 6 makes it publishable | private at first; public when its own blockers are gone |
| Reader | the Eolent team, reviewers of the experiment | someone who wants to see or run a RealWorld implementation |

### What goes where

| Path | Goes to |
|---|---|
| `agent/` (scripts, `lib/`, `brief.md`, `stages/`, `runs/`, `REPORT.md`, `RERUN-*.md`), `build/eolent-dotnet-ref.txt`, `build/eolent-react-ref.txt`, `build/hub-ref.txt`, `build/pack-eolent.sh`, `build/pack-kit.sh`, `build/eolent-feed/`, `.github/workflows/agent-build.yml` | the harness |
| `src/`, `tests/`, `site/` (with `site/kit`), `web/` (with `web/kit`), `deploy/`, `dev/`, `RealWorld.slnx`, `Directory.*.props`, `global.json`, `nuget.config`, `Dockerfile`, `.dockerignore`, `.editorconfig`, `.mcp.json`, `.nuget-feed/`, `AGENTS.md`, `DEPLOYMENT.md`, `README.md`, `NOTES.md`, `NOTICE`, `THIRD-PARTY.md`, `llms.txt` | the application |
| `build/fetch-realworld.sh`, `build/realworld-ref.txt`, `build/oracle-files.txt`, `build/e2e-files.txt`, `build/hub-ref.txt`, `build/eolent-feed/`, and copies of `agent/oracle.sh`, `agent/e2e.sh` and `agent/lib/api-proxy.mjs` as `build/oracle.sh`, `build/e2e.sh`, `build/api-proxy.mjs` | **both** (the application's CI runs them, so it cannot depend on the harness; the harness keeps its own for the agent): the application's CI runs the RealWorld Hurl and Playwright files from the pinned commit; the harness needs them to give the agent the same inputs. The application keeps its own copy; the harness copies the same ones from its stage lists (`accept.sh` writes `oracle-files.txt` today). |
| `.github/workflows/ci.yml`, `dco.yml` | the application (`dco.yml` in both) |
| `FINDINGS.md` of the accepted run (at the root today) | **both**: it is part of the run's unedited output and `AGENTS.md` and `NOTES.md` refer to it, so the application keeps it; the harness keeps every run's copy under `agent/runs/<id>/` |
| `PROVENANCE.md` | rewritten in the application: which runs produced it, with the numbers; the harness holds the evidence |

### Why the application repository gets a new history, not the old one renamed

The accepted outputs (`rwN: output of agent run <id>`) are the application's real history, and they should be there. The transcripts and logs are not, and they sit in the same commits under `agent/runs/`. So the application repository is made with `git filter-repo`, keeping only the application's paths of every commit of `main` and the `stage/*` branches (the tool is installed on the machine that did the plan). The harness repository stays as it is and loses the application's files in a normal commit, so its history is untouched. Before the application repository is ever public, its history is scanned for the operating-system user name, private repository names and secrets; a failing scan means the history is rewritten again or replaced by one commit, and that is decided at that point, not now.

### How the scripts change (one pull request in the harness)

- **`APP_DIR`** names a checkout of the application repository (default: a sibling folder `../eolent-realworld-example-app`).
- **`accept.sh <run-id>`** copies the run's `work` folder into `APP_DIR` on the branch `stage/<stage>` and commits there with the sign-off, then writes `agent/runs/<id>/ACCEPTED` (the application repository's commit) and copies the agent's `FINDINGS.md` and `NOTES.md` into `agent/runs/<id>/`. It no longer writes into this repository's root, so its long exclude list (`--exclude /agent --exclude /build ...`) goes away: the target contains only the application. The oracle files list is written into the application's `build/` as today.
- **`run.sh <stage>`** for a stage after rw1 seeds the run's folder from `APP_DIR` (where it now rsyncs the root). The full run (`rw9`) is unchanged.
- **`ship.sh <run-id>`** verifies, accepts, pushes the application's branch and opens its pull request in the application repository, and opens the harness pull request for the run's evidence (`agent/runs/<id>/`).
- **`verify.sh`** is unchanged (it checks the run's own folder), except that it no longer needs `.base` to survive: the run folder is copied into `agent/runs/<id>/work.tar.zst` when it finishes, so a run can be verified again after the temporary folder is gone. Open: the size of that archive (the applications are about 10 MB before compression; the runs directory is 29 MB today).
- **`replay.sh`** and **`report.py`** are unchanged.

### The application's own checks

The application repository gets `ci.yml` (build with warnings as errors, tests, manifests, the Hurl files, Playwright, the Compose check) from this repository, and its README says how to run it and what the agent built it from. Its `PROVENANCE.md` has one line per accepted run: the run id, the model, the cost, the verify result, and the harness commit that holds the evidence. While the harness is private the line says so and the numbers are the only evidence a reader sees.

## Steps

Each is a pull request unless it says otherwise; each needs the previous one.

0. **Keep the evidence that exists only in temporary folders.** Copy `FINDINGS.md`, `NOTES.md` and `PROVENANCE.md` of the six full runs (baseline and rerun) from their temporary folders into `agent/runs/<id>/`, after a scan for the operating-system user name. The three baseline runs' folders are at risk of being cleaned by the operating system first.
1. **Scripts take `APP_DIR`, runs keep their evidence.** The changes above, with the checks listed below.
2. **Create the application repository** (not a pull request: a new repository). `git filter-repo` over a fresh clone with the application's paths; push `main` and the `stage/*` branches; set the repository up as the others are (DCO, auto-delete of head branches, registration with the review bot's repository gate); first pull request there: the application's `ci.yml` and a README that says which parts are the agent's. Nothing is public.
3. **Remove the application from this repository.** One commit that deletes the application's paths and the application's workflows; this repository's README and the agent guide say where the application lives and how `accept.sh` finds it. The history stays.
4. **Check both sides.** From clean clones: (a) in the application repository, CI is green; (b) in the harness, `agent/verify.sh` of a stored run (from its archive) passes, and `agent/accept.sh` of it into an empty `APP_DIR` produces a tree identical to the application repository's accepted commit; (c) no path exists in both repositories except the ones the table names as shared.
5. **Update the references** (the strategy repository's plan and report; the project memory) as follows: the strategy repository's plan and report name `eolent-realworld` for both; they say which, and link the application repository. The project memory is updated.
6. **Make the harness publishable** (it will most probably become public, so this is part of the plan, not a later wish; one or more pull requests, and the repository stays private until all of it is done): (a) the committed transcripts are redacted again with the redaction of `agent/lib/harness.py` extended to the operating-system user name and absolute paths (they leak in the output of `ls -l`), and the redaction is a test over a fixture; (b) the scripts and the workflow stop naming private repositories and the read token that fetches packages (`build/pack-eolent.sh`, `build/pack-kit.sh`, `agent-build.yml`): the pins name public repositories or take a feed folder; (c) the licence terms of `build/eolent-feed/` are decided (or the feed is replaced by published packages); (d) the history of the harness repository is scanned for the same strings as the application's, and if the scan fails the history is rewritten with `git filter-repo` text replacement or the repository is published from a clean export; (e) `PROVENANCE.md` of the application then links to the public evidence instead of saying it is private.

## Checks

- A test of `accept.sh` on a fixture run folder: the target receives the application and only the application (no `agent/`, no `.cache`, no `bin`, no `obj`), the sign-off is there, `ACCEPTED` names the commit, and a second accept of the same run changes nothing.
- A test of `run.sh`'s seeding with a fixture `APP_DIR` (the stage run's folder holds the application's files and none of the harness's).
- `bash -n` on the changed scripts, and `shellcheck` if the machine has it.
- The scan before any publication: a list of strings (the operating-system user name, the private repository names, token prefixes) searched in the whole history of the application repository.

## Going public (not part of this plan)

The application repository is the one that can be public. Its blockers, recorded earlier: the Eolent packages are not published, so it builds from a committed feed whose licence terms are undecided; the history scan above; and the RealWorld guide's expectation that the framework has at least 300 stars, which Eolent does not have, so the realistic route is a standalone repository like the other examples, announced in the RealWorld discussions. The harness will most probably become public too (decided 2026-11-29): step 6 lists what it needs first, which is the same kind of work as the application's (redacted transcripts, no private names, a decided licence for the feed, a clean history). The application can go public before it, and neither waits for the other. None of this is done by this plan's first five steps.

## Decisions (2026-11-29)

Decided by the user: (1) the application repository is `eolent-realworld-example-app`; (2) the stage runs stay runnable; (3) the application repository gets the path-filtered history of every accepted stage, with a one-commit fallback if the history scan fails; (4) each run's `work` folder is archived, compressed, into the harness repository; (5) **the harness will most probably become public**, which adds step 6 and the redaction of the transcripts to this plan and removes the question of leaving it private for good.

Nothing is left open in this plan.
