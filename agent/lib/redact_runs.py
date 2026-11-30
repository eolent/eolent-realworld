#!/usr/bin/env python3
"""Redacts the committed evidence of the runs again: agent/runs/*/ (transcripts, logs, markdown, json). Only what identifies the machine (the home folder, the account names)
is replaced, in every file; the secret patterns of harness.py were applied when each transcript was written, and applied again to logs and reports they would damage ("secrets": "pass").
Usage: agent/lib/redact_runs.py [--check]       REDACT_NAMES=name1,name2 adds account names to the current user's
  without --check the files are rewritten where the redaction changes them, and the count of changed files is printed
  with --check nothing is written; the exit code is 1 when a file would change (the files are listed, never what was found)
The work archives (work.tar.gz) are only looked into: a name inside one is reported, not removed (an archive is the agent's own output; it is made again, not edited).
"""
import glob, io, os, sys, tarfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import harness

root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
check = "--check" in sys.argv
changed, archives = [], []
for path in sorted(glob.glob(os.path.join(root, "agent", "runs", "*", "*"))):
    if path.endswith(".tar.gz"):
        with tarfile.open(path) as t:
            for m in t:
                if m.isfile():
                    data = t.extractfile(m).read().decode("utf-8", "replace")
                    if any(n.lower() in data.lower() for n in harness.account_names()):
                        archives.append(os.path.relpath(path, root) + ": " + m.name)
        continue
    if not os.path.isfile(path) or os.path.basename(path).startswith("."):
        continue
    try:
        text = open(path, encoding="utf-8").read()
    except UnicodeDecodeError:
        continue
    new = harness.redact_account(text)
    if new != text:
        changed.append(os.path.relpath(path, root))
        if not check:
            open(path, "w", encoding="utf-8").write(new)
for f in changed:
    print(("would change " if check else "changed ") + f)
for a in archives:
    print("name inside archive " + a)
print(f"{len(changed)} file(s) {'would change' if check else 'changed'}, {len(archives)} archive member(s) with a name")
sys.exit(1 if (changed and check) or archives else 0)
