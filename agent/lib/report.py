#!/usr/bin/env python3
"""The replay and findings report: python3 agent/lib/report.py  (writes agent/REPORT.md)

- the accepted stage runs (rw1 to rw8, the ones agent/accepted-runs.md lists and those with an ACCEPTED file): cost, time, turns, tool calls, the sum
- every full run (rw9-*): the verify steps, the oracle result, cost, time, interventions
- the pass rate of the full runs, and where they differ
"""
import glob, json, os, re
root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
runs = os.path.join(root, "agent/runs")

def load(path, default=None):
    try:
        return json.load(open(path))
    except Exception:
        return default

def lines(path):
    try:
        return [json.loads(l) for l in open(path) if l.strip()]
    except Exception:
        return []

accepted_file = os.path.join(root, "agent", "accepted-runs.md")
prov = open(accepted_file).read() if os.path.exists(accepted_file) else ""
accepted = re.findall(r"- (rw\d): agent/runs/(\S+)", prov)
# runs that agent/accept.sh committed into the application repository leave an ACCEPTED file; they count even when the list above does not name them
listed = {rid for _, rid in accepted}
for f in sorted(glob.glob(os.path.join(runs, "rw*", "ACCEPTED"))):
    rid = os.path.basename(os.path.dirname(f))
    if rid not in listed:
        accepted.append((rid.split("-")[0], rid))
out = ["# Report of the agent runs", "", "Written by `agent/lib/report.py` from the files under `agent/runs/`.", "", "## Run 1 to 8: the application built stage by stage", "",
       "| Stage | Run | Model | Cost USD | Minutes | Turns | Tool calls |", "|---|---|---|---|---|---|---|"]
tot = dict(cost=0.0, sec=0, turns=0, calls=0)
for stage, rid in accepted:
    if stage == "rw9":
        continue
    m = load(os.path.join(runs, rid, "metrics.json"), {})
    out.append(f"| {stage} | {rid} | {m.get('model')} | {m.get('cost_usd', 0):.2f} | {round((m.get('wall_seconds') or 0)/60)} | {m.get('turns')} | {m.get('tool_calls_total')} |")
    tot["cost"] += m.get("cost_usd") or 0; tot["sec"] += m.get("wall_seconds") or 0; tot["turns"] += m.get("turns") or 0; tot["calls"] += m.get("tool_calls_total") or 0
out.append(f"| **sum** | | | **{tot['cost']:.2f}** | **{round(tot['sec']/60)}** | **{tot['turns']}** | **{tot['calls']}** |")
out += ["", "Stage runs were allowed logged interventions; none was needed in the agent's work (see each `interventions.md`). Harness defects found by a run are listed in its `review.md` where there is one, and fixed in the repository's history.", ""]
full = sorted(glob.glob(os.path.join(runs, "rw9-*")))
out += ["## The full runs (rw9), from an empty folder", "", "| Run | Packages | Cost USD | Minutes | Turns | Tool calls | Verify | Interventions |", "|---|---|---|---|---|---|---|---|"]
passes = 0
for d in full:
    rid = os.path.basename(d)
    m = load(os.path.join(d, "metrics.json"), {}); v = load(os.path.join(d, "verify.json"), {})
    steps = v.get("steps", {})
    ok = bool(steps) and all(x == "pass" for x in steps.values())
    passes += ok
    failed = ", ".join(k for k, x in steps.items() if x != "pass") or "-"
    # a PROVENANCE.md without a "Packages:" line is a source-mode run (the only mode before the packages were published)
    pt = open(os.path.join(d, "PROVENANCE.md")).read() if os.path.exists(os.path.join(d, "PROVENANCE.md")) else ""
    mode = (re.search(r"^- Packages: (published|source)\s*$", pt, re.M) or [None, "source"])[1]
    # a verification that needed a second restore is not a clean one
    retry = (" (restore retried, the retry failed too)" if steps.get("restore") != "pass" else " (restore retried)") if v.get("restore_retries") else ""
    iv = open(os.path.join(d, "interventions.md")).read().strip().startswith("None") if os.path.exists(os.path.join(d, "interventions.md")) else None
    out.append(f"| {rid} | {mode} | {(m.get('cost_usd') or 0):.2f} | {round((m.get('wall_seconds') or 0)/60)} | {m.get('turns')} | {m.get('tool_calls_total')} | {('all pass' if ok else 'failed: ' + failed) + retry} | {'none' if iv else 'see file'} |")
n = len(full)
out += ["", f"**Pass rate: {passes} of {n} full runs passed every verify step.**" if n else "No full run yet.", ""]
if n > 1:
    out += ["### Where the full runs differ", ""]
    allsteps = sorted({k for d in full for k in (load(os.path.join(d, 'verify.json'), {}).get('steps', {}))})
    out += ["| Step | " + " | ".join(os.path.basename(d)[4:12] for d in full) + " |", "|---|" + "---|" * n]
    for k in allsteps:
        out.append(f"| {k} | " + " | ".join(load(os.path.join(d, 'verify.json'), {}).get('steps', {}).get(k, '-') for d in full) + " |")
    out.append("")
    # red to green: how many oracle runs each needed
    out += ["### The oracle history of each run (runs of the oracle before the last red turned green)", ""]
    for d in full:
        h = lines(os.path.join(d, "oracle.jsonl"))
        out.append(f"- {os.path.basename(d)}: {len(h)} oracle runs, {sum(1 for r in h if r.get('status') == 'green')} green")
    out.append("")
open(os.path.join(root, "agent/REPORT.md"), "w").write("\n".join(out) + "\n")
print("\n".join(out))
