#!/usr/bin/env python3
"""Tests of the redaction of what identifies the machine (agent/lib/harness.py, agent/lib/redact_runs.py) on a fixture: a made-up account, no real name."""
import json, os, subprocess, sys, tempfile

here = os.path.dirname(os.path.abspath(__file__))
lib = os.path.join(here, "..", "lib")
env = dict(os.environ, HOME="/Users/zoltanxy", REDACT_NAMES="builder7,ab", USER="zoltanxy", LOGNAME="zoltanxy")

def run(code, **kw):
    return subprocess.run([sys.executable, "-I", "-c", "import sys, json; sys.path.insert(0, %r); import harness; %s" % (lib, code)], env=env, capture_output=True, text=True, check=True, **kw).stdout

def fail(msg):
    print("FAIL: " + msg, file=sys.stderr); sys.exit(1)

# the names: the home folder's, the current user's, the extra ones; "ab" is too short to replace
names = json.loads(run("print(json.dumps(harness.account_names()))"))
if sorted(names) != ["builder7", "zoltanxy"]: fail("account_names is %r" % names)

sample = "drwxr-xr-x@ 7 zoltanxy  staff  224 Nov 28 02:01 bin\n/Users/zoltanxy/Git/x -Users-ZoltanXY- builder7 ab authorization: Bearer abc123"
out = run("print(harness.redact(sys.stdin.read()))", input=sample)
for leaked in ("zoltanxy", "ZoltanXY", "builder7"):
    if leaked.lower() in out.lower(): fail("%s is still in the redacted text: %s" % (leaked, out))
if "ab" not in out or "~/Git/x" not in out or "[redacted]" not in out: fail("redaction changed too much or too little: " + out)

# redact_account leaves the secret patterns alone ("secrets": "pass" is a word of the report, not a secret)
if run("print(harness.redact_account(sys.stdin.read()))", input='"secrets": "pass"').strip() != '"secrets": "pass"': fail("redact_account touched a secret pattern")

# the tool over a fixture runs folder: --check fails and lists, a run rewrites, a second check passes
with tempfile.TemporaryDirectory() as d:
    for sub in ("agent/lib", "agent/runs/rw9-T"):
        os.makedirs(os.path.join(d, sub))
    for f in ("harness.py", "redact_runs.py"):
        open(os.path.join(d, "agent/lib", f), "w").write(open(os.path.join(lib, f)).read())
    open(os.path.join(d, "agent/runs/rw9-T/transcript.jsonl"), "w").write(json.dumps({"x": "owner zoltanxy here"}) + "\n")
    open(os.path.join(d, "agent/runs/rw9-T/verify.json"), "w").write('{ "secrets": "pass" }\n')
    tool = os.path.join(d, "agent/lib/redact_runs.py")
    if subprocess.run([sys.executable, tool, "--check"], env=env, capture_output=True).returncode != 1: fail("--check passed over a file with a name")
    if subprocess.run([sys.executable, tool], env=env, capture_output=True).returncode != 0: fail("the tool failed")
    if subprocess.run([sys.executable, tool, "--check"], env=env, capture_output=True).returncode != 0: fail("--check fails after the tool ran")
    if "zoltanxy" in open(os.path.join(d, "agent/runs/rw9-T/transcript.jsonl")).read(): fail("the name is still in the transcript")
    if open(os.path.join(d, "agent/runs/rw9-T/verify.json")).read() != '{ "secrets": "pass" }\n': fail("the report was changed")
print("ok")
