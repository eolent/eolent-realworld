The whole application is built, and every suite and check of RW9 passes. Nothing is committed, as the brief asks.

**Results (last runs)**
- **`oracle`** (all 13 Hurl files): green. It also passes against the Compose stack: `deploy/check.sh` builds the stack from scratch with throwaway secrets, runs the 13 files, removes the stack and its volumes, and was green.
- **`e2e`** (all 12 Playwright files): 140 passed, none failed or flaky in the final run. One test was flaky earlier; I fixed it.
- **`dev/conformance.sh`**: 42 passed, 0 failed, 4 skipped. The skips are deliberate. The `concurrency` group is off because the article update has no `If-Match` by decision 9 (it retries on conflict instead). `hostSwitch` is off because no principal here may switch tenants. Both are explained in `NOTES.md`.
- **Other checks**: `--manifests=check` matches; the build has no warnings; the architecture tests pass (6).
- **Own tests**: module 21, host 24, site 20 and admin web project 33. The site and admin also pass `typecheck` and `build`. The 24 host tests cover rules 4–7 of the brief and the stage tests: Production refusing to start, no secrets in logs, outbox or audit, the concurrent races, ownership on both surfaces, and the scope of the kernel's endpoint check. They need `dev/up.sh` running.

**Deviations**, each written in `NOTES.md`:
- Moderators also hold `Audit.AuditLogs.Read`, so the admin's audit screen and the conformance audit tests work.
- The kernel refuses `auditReads`, so a moderator's read of an account is recorded as an audit action in the service instead.
- The Compose stack replaces the template's "one public service by profile" with the site on 80/443 and the admin on its own port.

**What is left**
- One host test failed once and I couldn't reproduce it in about 20 reruns. My guess is that a build rewrote the host program while a start-up test was launching it; those tests now launch their own copy. If that guess is wrong, a flake may remain.
- The kernel caches permissions for up to 30 s, so promoting or demoting a moderator can take that long to apply.
- The admin is served over plain http unless `ADMIN_ADDRESS` is set to a domain.
- The site's sidebar lists every tag; a long-lived database would want a cap.

**Three most expensive findings** (full list in `FINDINGS.md`)
1. **About 25 min:** `module add` can neither leave out the native create nor generate screens for an entity that already exists. That forced me to redo the module, then remove the Account create form and its tests by hand.
2. **About 20 min:** there is no platform error code for a conflict. Returning 409 for a taken username meant a module error code plus `errors` and `localization` blocks in the manifest, which I learned from error messages and from the schema inside `Eolent.Kernel.dll`.
3. **About 20 min:** the deployment and conformance glue is left to the application. The template's Compose stack has one public service, there is no conformance helper for a host that issues its own tokens, and the fixtures assume `If-Match` on the one collection.
