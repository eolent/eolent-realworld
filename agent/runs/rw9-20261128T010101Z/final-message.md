The application is finished: every suite this stage decides passes, and the constraints hold. I'm stopping because it's done, not because I'm stuck.

**Results** (each suite run from a cold start in the final round)
- **`oracle`:** all 13 Hurl files pass (13/13).
- **`e2e`:** all 12 Playwright files pass, 140 tests.
- **`dev/conformance.sh`:** 47 pass, 0 fail. The 2 skipped tests are ones the suite itself skips for a deployment with a fixed tenant. A second run also passes, so the script can be re-run safely.
- **`deploy/check.sh`:** PASS. It builds the Compose stack from scratch, runs the 13 Hurl files against it (13/13), and always removes the stack and its volumes. It also confirms the stack refuses to start without each of the three secrets.
- **Checks:** the build has 0 warnings with warnings as errors, and the 6 architecture tests pass. `--manifests=check` passes.
- **My own tests:**
  - .NET: 31 tests. The ones under `Live/` need `dev/up.sh` running; this is written in `NOTES.md`. They cover every rule in decisions 4–7, including startup guards, the concurrent bootstrap, concurrent demotion and concurrent PUTs.
  - Admin (`web/`): 22 tests. Typecheck, tests and build all pass.
  - Public site (`site/`): 31 tests. Typecheck, tests and build all pass.

**Deviations, recorded in `NOTES.md`**
- **Comment update permission:** members hold `Conduit.Comments.Update` (own comments only). The generated native comment update needs it, and the conformance suite uses Comment as its resource because that update requires `If-Match`. Article's update has no `If-Match` (it retries on conflict instead, per decision 9).
- **Admin listing:** the admin is served on a second address (port 8081) in the Compose stack.
- **Vendored packages:** the Eolent packages are copied into the repository (`.nuget-feed/`, `web/kit/`, `site/kit/`). They aren't on nuget.org or npm, and the kit was installed from an absolute path outside the folder, so no clone or image build could have resolved it.

**What is left**
- The stack runs one host instance only.
- The template's backup and restore scripts were kept but never run against this stack.
- The admin has no sign-up or password reset; members register on the public site.

**The three most expensive findings** (all in `FINDINGS.md`)
1. **Conformance fixtures, about 45 min:** nothing in Eolent helps an application with its own accounts create tenant B or the five principals the suite needs. I wrote a token-minting command that only works in Development, host grants read from configuration, and a script that creates everything through the public APIs.
2. **Concurrent tag updates, about 30 min:** when a delete of a non-versioned row loses a race, the error comes back as a raw EF exception (a 500), not the kernel's conflict exception, so `ConflictRetry` never repeats it. Wrapping the update in a serialisable transaction didn't help either: its 3 retries ran out under 10 concurrent writers. I fixed it by making the tag rows versioned.
3. **Deployment rewrite, about 30 min** (with a related **~25 min** on the web template): the template's deployment and web project assume an external sign-in provider. Most of `compose.yaml`, `.env.example`, the web Dockerfile and Caddyfile and `DEPLOYMENT.md` had to be rewritten, and the admin got its own password sign-in.
