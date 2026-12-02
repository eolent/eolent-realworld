# The agent harness

This repository holds the harness that had an agent build RealWorld ("Conduit") on Eolent, from the RealWorld inputs alone, through Eolent's own agent surface, and the evidence of each run. The application it produced is in `eolent/eolent-realworld-example-app`. The plan is `briefs/realworld-conduit-plan-2026-11-27.md` in the strategy repository.

| File | What it is |
|---|---|
| `brief.md` | What to build, the inputs, the tools, the decisions and the constraints that matter more than passing. Same for every stage. |
| `stages/rwN.md`, `stages/rwN.files` | What a stage adds, and the Hurl files that decide it. |
| `run.sh <stage>` | Runs the agent headless in a folder of its own and records the run under `runs/<id>/`. |
| `oracle.sh` | The `oracle` command the agent runs: start the application (`dev/up.sh`), run Hurl files, stop it, log the result. |
| `verify.sh <id>` | Independent check of a run: build with warnings as errors, tests, manifest check, the Hurl files, a look for secrets. |
| `accept.sh <id>` | Copies a verified run into the application repository on a branch `stage/<stage>`, with a sign-off. |
| `accepted-runs.md` | The accepted stage runs rw1 to rw9 of 2026-11-27 (what `PROVENANCE.md` listed at the root while the application was here); `lib/report.py` reads it. |
| `lib/harness.py` | Drives the client with a wall-clock limit, redacts the event stream, writes the metrics and the network audit. |
| `runs/<id>/` | `prompt.md`, `PROVENANCE.md`, `transcript.jsonl` (redacted), `metrics.json`, `oracle.jsonl` (red to green), `network-audit.json`, `final-message.md`, `interventions.md`, `verify.json`; for the six full runs (rw9) also `FINDINGS.md` and `NOTES.md`, the agent's own report of where Eolent fell short and of its decisions, copied from the run's folder. |

The raw event stream stays in `agent/raw/` on the machine that ran the agent (ignored by git). `lib/harness.py` redacts what is committed: secrets, the home folder and the operating-system account name (also in `ls -l` output and in paths such as `-Users-<name>-`); `lib/redact_runs.py [--check]` applies the account part again to every file under `runs/`, and `lib/scan_history.py` looks for the account's names and any `LEAK_STRINGS` (comma separated) in the working tree, in all of the history and inside the work archives, and reports where, never what. `test/redact.test.py` tests the redaction on a made-up account.

**The Eolent packages, two modes.** `EOLENT_FROM=published` (the default) installs the published tool and templates from nuget.org (`build/install-eolent.sh`, the version in `build/eolent-version.txt`, and `dotnet-ef` at the version in `build/dotnet-ef-version.txt`, the Entity Framework Core 10.0.15 that the packages use; `PROVENANCE.md` records it); the agent's application restores its packages from nuget.org and installs the web kit from npm itself, and nothing is handed to it as a feed or as tarballs. `EOLENT_FROM=source` builds them from the commits in `build/eolent-dotnet-ref.txt` and `build/eolent-react-ref.txt` (`build/pack-eolent.sh`, `build/pack-kit.sh`; the commits of the `v0.1.0-alpha.1` tags now), for testing code that is not released: the prompt then carries a short section that says it overrides the stage text's sentence about npm and that the kit is tarballs in `$EOLENT_KIT`, and `PROVENANCE.md` says which kit was installed. For a repository that cannot be cloned anonymously, `EOLENT_DOTNET_SOURCE`, `EOLENT_REACT_SOURCE` and `HUB_SOURCE` name another clone URL or a local folder.

**What a stored run is verified with.** `PROVENANCE.md` of a run records `Packages: published|source` and every pin of that mode. The 14 runs made before the switch have no `Packages:` line, which means source mode, and none records the `eolent-react` commit: `build/pins/alpha.0.txt` has a row per run (its header says how the react column was derived). `verify.sh` reads the pins from there and hands them to the pack scripts as arguments (`--dotnet`, `--hub`, `--react`; `--version` and `--hub` for `install-eolent.sh`); the scripts stop when the commit they checked out, or the hub commit that eolent-dotnet names, is not the one asked for. A run with no pins is refused, never verified against the working tree. One exception, named here so it is not a surprise: the 14 first runs recorded no `dotnet-ef` version, so a rebuild of one takes `build/dotnet-ef-version.txt`; `verify.sh` never calls `dotnet-ef`, so this cannot change a verification result. The first restore of a verification is tried a second time (nuget.org times out now and then); `verify.json` has `restore_retries` and the report marks such a run as "restore retried".

## Rules of the run

- **Inputs:** only the pinned RealWorld commit (`build/realworld-ref.txt`): the API specification and Hurl files, the specification pages, the end-to-end specs, the stylesheet and the default avatar. No other implementation.
- **Tools:** the `eolent` MCP server and the same commands, the files that the application and its modules ship, the shell. Nothing from the web.
- **No hand edits.** A human writes the brief, reviews and accepts. If the agent cannot finish, the fix goes into Eolent in the repository that owns it and the stage is run again. An intervention (a hand edit of the application, or a hint the brief and Eolent's documents do not hold) is logged in `runs/<id>/interventions.md` with its reason and becomes a finding. Stages RW2 to RW8 may carry logged interventions; the accepted run (RW9) has none.
- **Pins:** `build/eolent-version.txt` (published mode), `build/hub-ref.txt` (the hub documents: the conformance suite is not in the published tool), `build/realworld-ref.txt`; for source mode `build/eolent-dotnet-ref.txt` and `build/eolent-react-ref.txt`. Source mode ignores `build/eolent-version.txt`: it builds the commits in those two files, which are still the `0.1.0-alpha.1` tag commits (`042b0a1` in `eolent-dotnet`, `403658d` in `eolent-react`; the published mode moved to `0.1.0-alpha.2` on 2026-12-02), so a source-mode run is a run of alpha.1 code until the two files are moved. The Eolent tool and templates are installed (or built) into `.cache/` in a .NET template hive and NuGet cache of their own; nothing of the machine's own setup is touched.

## Where the application is

The application is a repository of its own, `eolent/eolent-realworld-example-app` (the plan is `docs/plans/split-harness-and-application.md`). The scripts find it like this: `APP_DIR` when it is set, else the sibling folder `../eolent-realworld-example-app`; with neither they stop. `run.sh` seeds a stage after rw1 from it, `accept.sh` commits a verified run into it on `stage/<stage>`, and `ship.sh` opens its pull request and a pull request here with the run's evidence. The full run (rw9) needs neither.

Every run keeps, under `runs/<id>/`: `work.tar.gz` (the work folder without build output and dependencies, so that `verify.sh` can check the run again after the temporary folder is gone), `FINDINGS.md` and `NOTES.md` (the agent's own reports), and, after `accept.sh`, `ACCEPTED` (the application repository's commit). `archive-run.sh <id>` archives a run that was made before this. `agent/test/harness.test.sh` tests the scripts on fixtures.

## Run a stage

```bash
agent/run.sh rw1            # about an hour; costs money (the metrics say how much)
agent/verify.sh <run-id>
agent/accept.sh <run-id>    # commits on stage/rw1; push it and open a pull request
```

`CLAUDE_BIN` names the Claude Code binary when `claude` is not on the path; `MODEL`, `BUDGET_USD`, `TIMEOUT_SECONDS` override the defaults (model `claude-opus-5-5`, 60 USD, two hours).
