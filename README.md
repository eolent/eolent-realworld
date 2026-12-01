# eolent-realworld: the harness

This repository is the **experiment**: an AI agent built [RealWorld](https://github.com/realworld-apps/realworld) ("Conduit", a Medium-like blogging site) on [Eolent](https://github.com/eolent/eolent), alone, from an empty folder, against a written brief. What it holds is what the agent was given, how the run was driven and checked, and what each run left behind.

The **application the agent built is not here.** It is in [`eolent/eolent-realworld-example-app`](https://github.com/eolent/eolent-realworld-example-app), which keeps only the accepted output (and its history, one commit per accepted run). The two repositories have one direction of dependency: the harness produces, the application receives. Why they are separate is in [docs/plans/split-harness-and-application.md](docs/plans/split-harness-and-application.md).

| Where | What |
|---|---|
| `agent/brief.md`, `agent/stages/` | the input to the agent: the brief, the stage texts and their Hurl and Playwright file lists |
| `build/eolent-version.txt`, `build/hub-ref.txt`, `build/*-ref.txt`, `build/pins/`, `build/fetch-realworld.sh`, `build/install-eolent.sh`, `build/pack-*.sh` | the pins of the RealWorld files and of the Eolent packages (the published version; the commits of the same release for source mode; the pins of the stored runs), and the scripts that install or build them |
| `agent/*.sh`, `agent/lib/` | the scripts that run, verify, accept and report a run |
| `agent/runs/<id>/` | the evidence of each run: transcript, oracle history, verify logs, metrics, final message, the agent's `FINDINGS.md` and `NOTES.md`, and `work.tar.gz` (the work folder, so a run can be verified again) |
| `agent/REPORT.md`, `agent/RERUN-2026-11-29.md` | what the runs say: cost, time, turns, verify, findings |
| `docs/plans/` | plans for this repository |

## Use it

You need a clone of the application repository next to this one (`../eolent-realworld-example-app`), or `APP_DIR` pointing at one. The full run (`rw9`, from an empty folder) does not need it; the stage runs `rw2` to `rw8` start from it, and `accept.sh` commits a verified run into it.

```bash
agent/run.sh rw9            # about an hour; costs money (the metrics say how much)
agent/verify.sh <run-id>    # independent check, also from agent/runs/<id>/work.tar.gz
agent/accept.sh <run-id>    # commits on stage/<stage> of the application repository, writes agent/runs/<id>/ACCEPTED
agent/replay.sh 3           # three full runs and a report
agent/test/harness.test.sh  # the scripts' own tests (fixtures, no agent, no Docker)
```

More in [agent/README.md](agent/README.md).

## Licence and what is not here

[Apache-2.0](LICENSE), like Eolent. The RealWorld files the agent works from (the API specification, the Hurl and Playwright files, the stylesheet and the default avatar) are not in this repository: `build/fetch-realworld.sh` fetches them at the pinned commit of [realworld-apps/realworld](https://github.com/realworld-apps/realworld) (MIT), and the transcripts quote parts of them. The committed transcripts are redacted (secrets, the home folder, the account name of the machine that ran the agent); `agent/lib/redact_runs.py` and `agent/lib/scan_history.py` check that again before a publication.
