#!/usr/bin/env python3
"""Looks for what must not be published in the whole history of this repository: the current account's names, the strings in LEAK_STRINGS (comma separated: private repository names, token prefixes, e-mail domains ...),
in the text of every commit (added or removed), in commit messages and author fields, and inside every committed work archive (work.tar.gz).
Usage: agent/lib/scan_history.py [--tree]       --tree looks at the working tree and its archives only
Prints where something was found (kind, commit, path) and how many; never what. Exit code 1 when anything is found.
"""
import io, os, re, subprocess, sys, tarfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import harness

root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
strings = sorted(set(harness.account_names()) | {s for s in os.environ.get("LEAK_STRINGS", "").split(",") if len(s) >= 4}, key=str.lower)
if not strings:
    sys.exit("No strings to look for: the account's name is shorter than four characters and LEAK_STRINGS is empty.")
rx = re.compile("|".join(re.escape(s) for s in strings), re.I)

def git(*a, binary=False):
    p = subprocess.run(["git", "-C", root, *a], capture_output=True, check=True)
    return p.stdout if binary else p.stdout.decode("utf-8", "replace")

found = 0
def report(kind, where, n):
    global found
    found += 1
    print(f"{kind}: {where}: {n} match(es)")

def look_in_archive(data, where):
    try:
        with tarfile.open(fileobj=io.BytesIO(data)) as t:
            for m in t:
                if m.isfile():
                    n = len(rx.findall(t.extractfile(m).read().decode("utf-8", "replace")))
                    if n:
                        report("archive", f"{where} {m.name}", n)
    except tarfile.TarError:
        print(f"archive: {where}: not readable", file=sys.stderr)

if "--tree" in sys.argv:
    for path in git("ls-files").split("\n"):
        full = os.path.join(root, path)
        if not path or not os.path.isfile(full) or path.startswith("build/eolent-feed/"):
            continue
        data = open(full, "rb").read()
        if path.endswith(".tar.gz"):
            look_in_archive(data, path)
        elif b"\0" not in data:
            n = len(rx.findall(data.decode("utf-8", "replace")))
            if n:
                report("file", path, n)
    sys.exit(1 if found else 0)

# commit messages and the people on the commits
for line in git("log", "--all", "--format=%H%x00%an <%ae>%x00%cn <%ce>%x00%B%x01").split("\x01"):
    parts = line.strip("\n").split("\x00")
    if len(parts) == 4 and rx.search(" ".join(parts[1:])):
        report("commit", parts[0][:10], len(rx.findall(" ".join(parts[1:]))))
# the text of every change: one pickaxe per string (-S: added or removed anywhere), the paths are listed, the strings are not
for s in strings:
    out = git("log", "--all", "--no-renames", "-i", "-S" + s, "--format=COMMIT %h", "--name-only")
    commit = None
    seen = {}
    for l in out.split("\n"):
        if l.startswith("COMMIT "):
            commit = l[7:]
        elif l:
            seen.setdefault(l, []).append(commit)
    for path, commits in sorted(seen.items()):
        if path.startswith("build/eolent-feed/"):
            continue
        report("history", f"{path} (commits {', '.join(commits[:4])}{' ...' if len(commits) > 4 else ''})", len(commits))
# the archives, once per distinct blob
blobs = {}
for l in git("rev-list", "--objects", "--all").split("\n"):
    if l.endswith("work.tar.gz"):
        sha, path = l.split(" ", 1)
        blobs.setdefault(sha, path)
for sha, path in blobs.items():
    look_in_archive(git("cat-file", "blob", sha, binary=True), f"{path} ({sha[:10]})")
sys.exit(1 if found else 0)
