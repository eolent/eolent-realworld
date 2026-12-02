# Contributing to eolent-realworld

This repository follows the contribution rules of the hub: [CONTRIBUTING.md in eolent/eolent](https://github.com/eolent/eolent/blob/main/CONTRIBUTING.md). The points that matter here:

1. Keep pull requests small and focused on one change.
2. Sign off every commit with `git commit -s`. The DCO check in CI rejects commits without a `Signed-off-by` line ([ADR 0002](https://github.com/eolent/eolent/blob/main/docs/adr/0002-developer-certificate-of-origin.md)). For commits you already made: `git rebase --signoff main`, then `git push --force-with-lease` to your pull request branch (the rebase rewrites the commits, so a plain push is rejected; `main` itself does not accept force pushes).
3. Run `bash agent/test/harness.test.sh` and `python3 agent/test/redact.test.py` before opening a pull request.
4. The folders under `agent/runs/` are evidence of runs that happened: do not edit them by hand. A change to how a run is verified or reported goes into the scripts, and a stored run keeps the pins it recorded (`build/pins/`).
5. Never commit secrets, credentials or personal data. Transcripts are redacted by the scripts before they are committed; `agent/lib/redact_runs.py --check` and `agent/lib/scan_history.py` must stay clean.

Running the agent costs money (about 25 USD a full run); pull requests do not start runs. By contributing, you agree that your contributions are licensed under the Apache License 2.0.
