RW5 is done: the stage's suites pass and the constraints hold.

## Results
- **Hurl suite (`oracle`):** all 13 files pass (157 requests), on a full start and stop through `dev/up.sh` and `dev/down.sh`.
- **Conformance suite (`dev/conformance.sh`):** 46 tests, 42 pass, 0 fail, 4 skipped. The skips are fixture choices, recorded in `NOTES.md`:
  - **`concurrency`:** that test expects a 428 when a PATCH has no `If-Match`. Decision 9 makes the article update last-write-wins with retries, so the application is right and the fixtures leave the capability out.
  - **`hostSwitch` (3 tests):** RealWorld has no host operators, so no caller can hold the tenant-switching permission.
- **.NET checks:** the build has no warnings or errors. Tests pass: architecture 6, module 74, host 59 (9 of them new). `--manifests=check` passes. The OpenAPI description lists the native operations of Account, Article and Comment and nothing under `/api/*`.
- **Web project:** typecheck, 26 tests and the build pass, and the `web/` Docker image builds. The tests the stage asks for are in `moderation.test.tsx`:
  - a member sees no remove button, even on its own article or comment;
  - a moderator sees one on every article and comment row;
  - a member has no Account screen.
  - When I switched the gate to `Delete`, two of these failed, so they do check the gate.

## Deviations (all in `NOTES.md`)
- **Tenant B in development databases.** The suite needs two real tenants: a token naming a tenant that doesn't exist gets a 401. A host mode, `--dev-principals`, creates tenant B and its moderator once and prints the tokens.
  - It only runs in Development and only with the development signing key.
  - A Production host refuses to start with that key, and the startup checks stop it before the mode is reached.
  - Tests cover the refusals and check that nothing in the database is touched.
- **Moderators can read the audit log** (`Audit.AuditLogs.Read`), which the brief's table doesn't list. The audit tests need it. A host-level wrapper around the grant store adds it, so the Conduit module never names the audit module's permission.
- **The native article PATCH now checks an `If-Match` when one is sent** (stale gives 412), but still doesn't require one. Before, a stale `If-Match` was silently overwritten.
- **The admin's sign-in** (`web/src/session.ts`) uses the kit's `AuthSession` contract over `POST /api/users/login`. The OIDC parts are gone: `oidc-client-ts`, the `VITE_*` settings, the identity provider in the Caddyfile's security policy and in `deploy/compose.yaml`. No package was added. The `@eolent/*` tarballs are copied into `web/kit/`; the template's install method would have written this machine's absolute path into `package.json`.

## Left
- The RealWorld site and its Playwright suite (later stages).
- No set-moderator button in the Account screen (the stage didn't ask for one).
- From earlier stages: the audited read of e-mail addresses by moderators, and audit entries for rows removed by an article's cascade delete.
- The full `deploy/` stack was not run; only the web image build was checked.

## The three most expensive findings
1. **The conformance suite needs two tenants and their callers (~25 min).** A fixed-tenant application without the identity module has no way to provide them. Nothing documents how such a deployment should set up tenant B or mint test tokens.
2. **The web template only knows OIDC sign-in (~20 min).** `AuthSession.signIn(returnTo)` is built for a redirect and takes no credentials. The `Dockerfile`, Caddyfile and compose file all assume an identity provider.
3. **`--ui` refuses an entity that already exists (~15 min).** I generated the screens in a throwaway copy of the application and moved them over. The generated screens also follow the `--field` list rather than the real operations: a create form for Account, an update form for Comment, a body column the article list doesn't return. Only `eolent web sync` plus the type check caught these.
