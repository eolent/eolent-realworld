# Review of run rw1-20261127T184719Z

Reviewer notes, written after the run (the run itself had no intervention):

- **Finding 1 of the run is a defect of the harness, not of Eolent.** `build/pack-eolent.sh` built the command line tool with the hub documents but packed it without them (`dotnet pack --no-build` was not given `-p:EolentHubPath`), so `search_docs` answered "no snapshot". Fixed in this pull request; the next runs have the documents. The minutes it cost (~20) are the harness's.
- **Verification** (`verify.json`): the first attempt failed at the tests because the host tests expect the database that `dev/up.sh` starts; `agent/verify.sh` and CI now start it before the tests. The second attempt passed every step. Not a defect of the run: the brief did not say the harness starts the application, now it does.
- Findings 2 to 11 stand as written in `FINDINGS.md` at the repository root; findings 2 (a host without the identity module), 3 (no in-process host test seam), 4 (no secret or internal field in the generator) and 10 (`eolent new` always makes a subfolder) are candidates for items in eolent-dotnet.
- Deviations (`NOTES.md`): `PUT /api/user` already retries a lost race; `set-moderator` takes `{"moderator": bool}`. Left: audited read of the e-mail (the kernel refuses `auditReads`), permission cache up to 30 s stale after a promotion.
