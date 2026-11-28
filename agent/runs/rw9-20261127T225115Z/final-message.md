I've built the whole application from the empty folder. Every suite the stage names passes, and I believe the brief's constraints hold, with five deviations written in `NOTES.md` (listed below).

**Results (final runs, from a clean start)**
- **Hurl (`oracle`, no names):** 13 of 13 files pass. They passed on the first run of the backend and stayed green.
- **Playwright (`e2e`, all 12 files):** 140 tests passed, none flaky. An earlier full run had one flaky test (a registration call from the test runner timed out after 5 s and passed on retry). It did not happen again.
- **`deploy/check.sh`:** green. It builds and starts the Compose stack from scratch on ports 18088/18089 with throwaway secrets, serves the site, the admin and `/api`, passes all 13 Hurl files, and removes its containers, volumes and secrets file afterwards.
- **`dev/conformance.sh`:** 45 pass, 0 fail, 4 skipped. The skipped ones need a host principal that may switch tenants, which a single-tenant app with no host operators doesn't have.
- **.NET:** the solution builds with 0 warnings (warnings are errors). Tests: 14 unit, 6 architecture, and 26 integration that need `dev/up.sh` running. They cover each rule of decisions 4–7 (including the Production startup refusals and the concurrent bootstrap and demotions) and the ownership, moderation, cascade and concurrency rules of RW2–RW4. `--manifests=check` passes.
- **Admin `web/`:** typecheck, 24 tests and build pass. **Public `site/`:** typecheck, 30 tests and build pass.

**Deviations (each explained in `NOTES.md`)**
- `.RetriesOnConflict()` is not on the native article `PATCH`: the kernel refuses it next to `RequiresIfMatch()`, and conformance needs If-Match there. The PATCH still runs through `ConflictRetry`; the declaration is on `set-moderator` instead.
- Moderators also hold `Audit.AuditLogs.Read`, so someone can read the audit log.
- The `set-moderator` body property is called `moderator`, so nothing in the OpenAPI description names the `isModerator` flag.
- The site loads no fonts or Ionicons from a CDN; I drew the seven icons with my own CSS and the fonts fall back to the system's.
- The admin is served on its own port (8089), because its routes and the site's both sit at the root.

**What is left**
- The `NOTICE` copyright line names the RealWorld project rather than quoting its licence file, because that file wasn't in the inputs. It should be checked against RealWorld's `LICENSE` before redistributing.

**Three most expensive findings (from `FINDINGS.md`)**
1. **Undocumented kernel APIs (about 45 min).** `search_docs` returned nothing for `IGrantStore`, `MapEolentAccess` or `FixedTenantId`, and the packages' XML docs omit `ConflictRetry`, `ConcurrencyConflictException` and `RetriesOnConflict`. I wrote my own retry before discovering the kernel's, then had to probe what it retries: only its own conflict exception, not EF's `DbUpdateConcurrencyException` or PostgreSQL serialization failures.
2. **Lock files with the wrong package hashes (about 35 min).** The template-written lock files don't match the Eolent packages actually installed. Local builds pass, but a locked restore in a clean Docker container fails. On top of that, the Eolent packages aren't on nuget.org and the template creates no `.nuget-feed`, even though its Dockerfile expects one.
3. **The web template and deploy kit assume an external identity provider (about 30 min, plus 25 for the deploy kit).** The admin's sign-in is OIDC-only, so I wrote a password session over `POST /api/users/login`. The template's Compose stack requires the provider's settings, so I rewrote it.

Nothing is committed and `git init` was not run. The dev stack is stopped.
