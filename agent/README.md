# The agent harness

This repository holds RealWorld ("Conduit") built on Eolent **by an agent**, from the RealWorld inputs alone, through Eolent's own agent surface. The run is the evidence; the plan is `briefs/realworld-conduit-plan-2026-11-27.md` in the strategy repository.

| File | What it is |
|---|---|
| `brief.md` | What to build, the inputs, the tools, the decisions and the constraints that matter more than passing. Same for every stage. |
| `stages/rwN.md`, `stages/rwN.files` | What a stage adds, and the Hurl files that decide it. |
| `run.sh <stage>` | Runs the agent headless in a folder of its own and records the run under `runs/<id>/`. |
| `oracle.sh` | The `oracle` command the agent runs: start the application (`dev/up.sh`), run Hurl files, stop it, log the result. |
| `verify.sh <id>` | Independent check of a run: build with warnings as errors, tests, manifest check, the Hurl files, a look for secrets. |
| `accept.sh <id>` | Copies a verified run into this repository on a branch `stage/<stage>`, with a sign-off. |
| `lib/harness.py` | Drives the client with a wall-clock limit, redacts the event stream, writes the metrics and the network audit. |
| `runs/<id>/` | `prompt.md`, `PROVENANCE.md`, `transcript.jsonl` (redacted), `metrics.json`, `oracle.jsonl` (red to green), `network-audit.json`, `final-message.md`, `interventions.md`, `verify.json`; for the six full runs (rw9) also `FINDINGS.md` and `NOTES.md`, the agent's own report of where Eolent fell short and of its decisions, copied from the run's folder. |

The raw event stream stays in `agent/raw/` on the machine that ran the agent (ignored by git).

## Rules of the run

- **Inputs:** only the pinned RealWorld commit (`build/realworld-ref.txt`): the API specification and Hurl files, the specification pages, the end-to-end specs, the stylesheet and the default avatar. No other implementation.
- **Tools:** the `eolent` MCP server and the same commands, the files that the application and its modules ship, the shell. Nothing from the web.
- **No hand edits.** A human writes the brief, reviews and accepts. If the agent cannot finish, the fix goes into Eolent in the repository that owns it and the stage is run again. An intervention (a hand edit of the application, or a hint the brief and Eolent's documents do not hold) is logged in `runs/<id>/interventions.md` with its reason and becomes a finding. Stages RW2 to RW8 may carry logged interventions; the accepted run (RW9) has none.
- **Pins:** `build/eolent-dotnet-ref.txt` (the packages are built from this commit until they are on nuget.org), `build/realworld-ref.txt`. The Eolent packages, templates and tool are built into `.cache/` in a .NET template hive and NuGet cache of their own (`build/pack-eolent.sh`); nothing of the machine's own setup is touched.

## Run a stage

```bash
agent/run.sh rw1            # about an hour; costs money (the metrics say how much)
agent/verify.sh <run-id>
agent/accept.sh <run-id>    # commits on stage/rw1; push it and open a pull request
```

`CLAUDE_BIN` names the Claude Code binary when `claude` is not on the path; `MODEL`, `BUDGET_USD`, `TIMEOUT_SECONDS` override the defaults (model `claude-opus-5-5`, 60 USD, two hours).
