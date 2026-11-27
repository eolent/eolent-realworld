#!/usr/bin/env python3
"""The body of the pull request of a stage, from the run folder: python3 pr_body.py <run-folder>"""
import json, os, sys
run = sys.argv[1]
rid = os.path.basename(run.rstrip("/"))
m = json.load(open(os.path.join(run, "metrics.json")))
v = json.load(open(os.path.join(run, "verify.json")))
steps = ", ".join(f"{k} {s}" for k, s in v["steps"].items())
print(f"""An agent stage of the RealWorld plan. The application files are what run `{rid}` produced, unedited; the brief, the transcript (redacted), the oracle history, the findings and the interventions are under `agent/runs/{rid}/`. Read the transcript as well as the diff.

- Run: {m['cost_usd']:.2f} USD, {round(m['wall_seconds'] / 60)} min, {m['turns']} turns, {m['model']}.
- `agent/verify.sh` (independent of the agent): {steps}.
- The agent's final message: `agent/runs/{rid}/final-message.md`; its findings: `FINDINGS.md`.

🤖 Generated with [Claude Code](https://claude.com/claude-code)""")
