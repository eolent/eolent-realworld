RW1 is finished: both stage suites pass and the brief's constraints hold. Nothing is committed and I didn't run `git init`.

**Oracle:** `oracle auth errors_auth` passes both files (43 requests). It passes when it starts and stops the app itself through `dev/up.sh` / `dev/down.sh`, and also with `--running`.

**Checks:**
- The build has 0 warnings (warnings are errors).
- `--manifests=check` passes.
- `dotnet test` passes: architecture 6, module 25, host 28.
- The 28 host tests run the real host in Production on a fresh PostgreSQL database each, so `dev/up.sh` has to be running first. They cover every test the stage asks for, including:
  - startup refusal for each bad signing key and each bad bootstrap password;
  - no secrets in logs, outbox rows, audit entries or events, and the audit entry for a new account has the hash redacted;
  - two concurrent demotions of the only two moderators end with one, over 5 rounds;
  - two hosts starting at once both succeed with one moderator;
  - the kernel's undeclared-endpoint check reports `/api/v1/` and ignores `/api/`.

**Deviations (in `NOTES.md`):**
- `PUT /api/user` already retries a lost race (`ConflictRetry`), though the brief asks for that from RW3. When the retries run out it answers `503 {"errors":{"server":["is busy, try again"]}}` with `Retry-After`.
- The body of `set-moderator` is `{"moderator": bool}` rather than `isModerator`, so the OpenAPI description never names the flag.

**What's left:**
- **Moderator e-mail reads aren't audited.** The kernel refuses a manifest that turns on audited reads, so there is no mechanism for it yet.
- **Permission changes lag.** After a promotion or demotion, the caller's permissions can be up to 30 s stale because they are cached and an application's grant store can't clear that cache. The flag in the database changes at once.
- **Deploy kit not run.** I changed the host's settings in `deploy/` to RealWorld's own secrets, but left the web part alone and haven't run the kit.
- **Later stages:** articles, comments, profiles, tags, favorites, follows, and the web project.

**Three most expensive findings (all 11 are in `FINDINGS.md`):**
1. **No Eolent documentation through the MCP server (~20 min).** `search_docs` has no Eolent documents in this build. I learned the API from the XML docs in the NuGet package cache, and pulled the manifest schema and the tenants module's manifest and message files out of the DLLs. I did not read the eolent-dotnet source checkout that is on this machine.
2. **No host template without the identity module (~20 min).** There is no option for a host that issues its own tokens. I rewired it by hand: removed identity, added HS256 issue and validation with both `Token` and `Bearer`, registered the grant store, and edited the deploy files.
3. **No way to test the host in-process (~15 min).** The template host has no seam for that and there is no host test project. I moved the setup into `RealWorldHost.Build` and wrote a harness that runs it on a random port against a throwaway database, without adding a package.
