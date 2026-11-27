#!/usr/bin/env python3
"""Writes agent/stages/rw9.md (and .files, .e2e): the whole application from an empty folder, made of the texts of the eight stages. Run it again when a stage text changes."""
import glob, os, re
root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
stages = sorted(glob.glob(os.path.join(root, "agent/stages/rw[1-8].md")))
parts = []
for path in stages:
    name = os.path.basename(path)[:-3]
    text = open(path).read()
    text = re.sub(r"^# Stage (RW\d): ", r"## Part \1: ", text, count=1, flags=re.M)
    parts.append(text.strip())
intro = """# Stage RW9: the whole application, from an empty folder

You start in an empty folder and build the whole application: every Hurl file and every Playwright file of the pinned RealWorld commit pass, the native surface passes the Eolent conformance suite and `--manifests=check`, the admin screens have their permission tests, and the Compose stack comes up and answers the Hurl suite. **No human intervenes in this run**: nobody answers a question, nobody edits a file. If you cannot find something in the brief, the tools or the documents that the application and its modules ship, that is a finding; write it down and decide.

The brief above holds for every part. Below are the eight parts that were built one after the other when the application was made stage by stage; you build all of them, in the order that suits you (the first part is the foundation). Where a part says "the application of the stages before", it means what you have built so far; the folder you start in is empty, so there is no copy to read, and `NOTES.md` and `FINDINGS.md` are yours to create (keep a section per part). The commands `oracle` (Hurl) and `e2e` (Playwright) exist from the start; `$EOLENT_CONFORMANCE` and `$EOLENT_KIT` are set.

**Suites that decide**: all 13 Hurl files (`oracle` with no names), all 12 Playwright files (`e2e` with no names), `dev/conformance.sh`, `deploy/check.sh`, and the checks of every part.

"""
open(os.path.join(root, "agent/stages/rw9.md"), "w").write(intro + "\n\n".join(parts) + "\n")
hurl = sorted({l.strip() for p in glob.glob(os.path.join(root, "agent/stages/rw[1-8].files")) for l in open(p) if l.strip()})
e2e = sorted({l.strip() for p in glob.glob(os.path.join(root, "agent/stages/rw[1-8].e2e")) for l in open(p) if l.strip()})
open(os.path.join(root, "agent/stages/rw9.files"), "w").write("\n".join(hurl) + "\n")
open(os.path.join(root, "agent/stages/rw9.e2e"), "w").write("\n".join(e2e) + "\n")
print(len(hurl), "hurl files,", len(e2e), "e2e files")
