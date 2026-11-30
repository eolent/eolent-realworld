# Notes

A short log, newest last: deviations from the brief's "What is decided", design choices a reader would not guess, and what is left.

## Part RW1: accounts and tokens

- The application was made with `eolent new RealWorld --auth own` (the host issues its own HS256 tokens with the kernel's `AddEolentOwnTokens`), then `web/` (`eolent web add`) and `eolent module add Conduit --entity Account --ui`, so the admin screens of `Account` are generated too.
- **Accounts** are the module's `Account` entity: username, e-mail (stored in lower case, unique per tenant), bio, image, `PasswordHash` (PBKDF2-HMAC-SHA512 of the runtime, 210 000 iterations, 16-byte salt, `pbkdf2-sha512$iter$salt$hash`) and `IsModerator`. Neither the hash nor the flag is in any request or response record; `sensitiveProperties` lists `passwordHash` and `email`.
- **Tokens**: `AddEolentOwnTokens` (HS256, claims `sub` = account id and `tenant_id`), lifetime 24 hours. `Authorization: Token <jwt>` is rewritten to `Bearer <jwt>` by a small middleware before `UseAuthentication`, so the kernel's own bearer handler checks both.
- **Grants**: `ConduitGrantStore` (Infrastructure) reads the account in the tenant asked about: an account holds the member set, a moderator the moderator set (`ConduitPermissions`). **Deviation**: the moderator set also holds `Audit.AuditLogs.Read` (the admin's audit screen and the conformance audit tests need a reader of the log). A principal that is not an account holds nothing. The kernel caches grants for up to 30 s, so a promotion or demotion takes effect within that time.
- **Errors of the surface**: `RealWorldErrors` middleware, mapped with `UseWhen` for `/api` but not `/api/v1`, placed right after `UseEolentProblemDetails()` and before routing and `UseEolentAuthenticationCheck()`. It maps exceptions (validation 422, `ConduitResourceException` 403/404 with the resource, the taken codes 409, bad credentials 401) and the empty 401/403/404/405 of the framework. A 403/404 that carries no resource (from `RequirePermission` or an unknown route) is reported under the resource the endpoint declares with `SurfaceResource` metadata, or `resource`.
- **Moderator bootstrap**: `ConduitBootstrap` (hosted service, after the tenants bootstrap) calls `AccountService.EnsureBootstrapModeratorAsync` in a serialisable transaction; when another instance's insert won, it succeeds only if the moderator that exists is the configured username and e-mail. A configured username/e-mail that a member already uses stops the start (it is never promoted). **set-moderator** counts and changes in one serialisable transaction; demoting the last moderator is 409 `Conduit.Accounts.LastModerator`. Its body is `{"moderator": true|false}` (not `isModerator`, so the description never names the flag).
- **Startup checks**: `ConduitStartupChecks` runs before `builder.Build()`: outside Development the signing key must be present, at least 32 bytes and not a development key, and `Conduit:Bootstrap:Moderator:Password` present, at least 12 characters and not a development value (with username and e-mail). The development values live in `appsettings.Development.json` only and say `development-only`.
- **Audited reads**: the native `GET /api/v1/accounts` and `GET /api/v1/accounts/{id}` record an audit action `read` per account shown, committed before the response (the kernel refuses `auditReads`; see FINDINGS).
- **Validation** lives in FluentValidation validators of the Application layer, with the platform item codes; the surface maps `Eolent.Validation.Required` to `can't be blank` and every other item code to `is invalid`, keyed by the first segment of the item's pointer.
- **Self-follow** is refused with 403 `{"errors":{"profile":["forbidden"]}}` (the Hurl files do not decide it).
- **Tests that need the database** (the HTTP tests in `tests/RealWorld.Host.Tests`) expect `dev/up.sh` to be running (http://localhost:8000); they skip with a message when it is not.

## Part RW2: profiles and follows

- `ProfileService` (Application) serves the profile, follow and unfollow for the surface (and for a later native surface). `Follow` is a join entity with a unique pair and foreign keys to both accounts; no native endpoint. A profile never carries an e-mail address; `following` is per caller (false for an anonymous one). Following oneself is 403 `profile forbidden`; an unknown username 404 `profile not found`.

## Part RW3 and RW4: articles, tags, feed, comments, favorites

- `Article` and `Comment` come from `eolent entity add --delete --ui` (`Comment` also `--no-update`); `Follow`, `ArticleTag` and `Favorite` are join entities written by hand with unique pairs and no native endpoint. Every foreign key inside the module includes the tenant (alternate keys `(TenantId, Id)`); deleting an article removes its tags, favorites and comments explicitly in one unit of work (so the audit records them) and the foreign keys cascade as a safety net.
- **Slugs**: the title in lower-case ASCII words; when that slug is taken, a suffix of the last 12 hex digits of the article's UUIDv7 (random bits). Two concurrent creates of the same title: the loser of the unique index is created again in a new scope and gets the suffix. The slug never changes.
- **Tag order** is a `Position` column; the list keeps the order sent; repeats are dropped. `GET /api/tags` lists every tag in use, most used first.
- **Comment ids** on the surface are integers: `Comment.Number` from the kernel's gap-free series (`IRequiresNumber`, key `conduit.comment`, made with `ISequenceAdmin.EnsureAsync`), unique per tenant. The native API keeps the UUID `id` and shows `number` too.
- **Counts** (favorites, articlesCount) come from queries; nothing is stored.
- **Times** are stored truncated to the millisecond and the surface writes them as `yyyy-MM-ddTHH:mm:ss.fffZ`, so a read equals the create response.
- **Update without If-Match (decision 9)**: `PUT /api/articles/{slug}`, `PUT /api/user` and the native `PATCH /api/v1/articles/{id}` run their use case through `ConflictRetry` (new scope per attempt); the native PATCH declares `.RetriesOnConflict()` and no `If-Match`. **The 503 of an exhausted retry** is mapped by the surface to `503` with `Retry-After: 2` and `{"errors":{"article":["is busy, try again"]}}`.
- **Ownership** is in the services: update and delete own only (403 `forbidden`); delete of another's article or comment needs `Conduit.Articles.Moderate`/`Conduit.Comments.Moderate` on top of the endpoint's `Delete`. The same services serve both surfaces.
- **Favorite races**: a concurrent favorite of the same pair hits the unique index; the loser treats it as done (one row, no error). Follow does the same.

## Part RW5: the native surface

- **Conformance**: `dev/conformance.sh` (starts nothing) mints the fixture tokens with the host's development helper `--conformance-fixtures` (refuses outside Development like `--mint-token`; no endpoint): it provisions tenant B with the tenants module's `TenantProvisioner`, makes the accounts `conformance-a` (tenant A) and `conformance-b` (tenant B) as moderators through the module's own use cases, a limited principal (a subject of tenant A that is no account) and a host principal. Resource: `/api/v1/articles`.
- **The fixtures leave out the `concurrency` capability on purpose**: the one collection with a native create, `Article`, has no `If-Match` on its update by decision 9 (`RetriesOnConflict`), so "a change without If-Match returns 428" cannot hold; the application is right and the fixture says so. `hostSwitch` is left out: no principal of this application holds `Tenants.Tenants.Switch`.
- **Admin web project** (`web/`): `eolent web add`, then the generated screens of `Account` (`module add --ui`), `Article` and `Comment` (`entity add --ui`), the kit tarballs vendored in `web/kit/` and referenced as `file:./kit/...`. The session is the template's `createPasswordSession`, changed to log in through `POST /api/users/login` (RealWorld body and answer). The Account screen lost its create form (no native create). The Remove button of Article and Comment asks for `Conduit.<Plural>.Moderate` (the generated `removePermission` constant, whose comment foresaw this case); the tests say a member sees no Remove even on its own row, a moderator sees one on every row, and a member has no Account screen.

## Part RW6 and RW7: the public site

- `site/`: Vite, React 19, TanStack Router (code-based routes) and Query, the shared stylesheet and default avatar in `site/public/`, the Ionicons 2 and Google Fonts stylesheets from the CDNs the specification names. No Tailwind, no `@eolent/ui` or `@eolent/shell`.
- **Kit reuse**: `@eolent/api-client` (`createClientFor<paths>` typed from the pinned `specs/api/openapi.yml`, copied to `site/openapi/realworld.yml`; `parseError` reads `{"errors": {...}}` into the Problem as `realworldErrors`) and `@eolent/core` (the site's session implements the kit's `AuthSession` and is provided with `AuthProvider`). The kit's `createPasswordSession` does not fit: it keeps JSON in `sessionStorage`, the specification wants the raw JWT in `localStorage["jwtToken"]`, and the site needs the four states of the debug contract.
- **Auth states**: no token → unauthenticated; `GET /user` answers a user → authenticated; a 4xx → the token is dropped; a 5xx, a network failure, a body that is not JSON or not a user → "unavailable" (token kept, "Connecting to the server…" in the navbar, a retry every 10 s). A 401 on any other call does not end the session (the settings page must keep its form and show the error).
- **Never HTML from the API**: no `dangerouslySetInnerHTML` anywhere; the article body goes through a small Markdown renderer of our own that builds React elements (raw HTML stays text, links keep http(s)/mailto/relative only, headings move one level down so the page keeps one `h1`); images are http(s) URLs or the default avatar. A Markdown library would have meant a dozen packages in the licence list for what the specification asks.
- **Selector strictness**: several e2e assertions are strict (`toBeVisible` on a selector that must match one element). The profile page renders `.profile-page` without `.user-info` while loading or failing, and the anonymous comment notice has no second `a[href="/login"]`.
- Page size 10; tags of the sidebar: all of them, most used first (a newly created tag must be visible in the e2e files).
- **Development CORS**: the host allows http://localhost:3000, 5173 and 4173 in Development only (`Cors:Origins`); a deployment serves the site and the API from one address.
- `dev/seed.sh` uses only the public API (register or log in `johndoe`, two tagged articles, one comment), idempotent.

## Part RW8: the stack in Compose

- `deploy/compose.yaml`: `postgres`, `migrate` (`--migrate`, the template's means), `host` (Production), `site` (Caddy: the built site, `/api` and `/openapi` proxied, so one address serves both) and `admin` (the template's web image on `ADMIN_PORT`). **Deviation from the template**: the profiles `api`/`web` and the `TENANT_*` variables are gone: the site is always the public service, the admin always runs, and the one tenant is in `appsettings.json` (its id is the fixed tenant of the application, so it is not a deployment setting).
- Every secret (`POSTGRES_PASSWORD`, `TOKENS_SIGNINGKEY`, `MODERATOR_PASSWORD`) comes from `deploy/.env` (ignored by git); `compose.yaml` uses `${VAR:?}` for each, so a missing one stops Compose; `migrate` runs the host's start-up and needs the same secrets.
- `deploy/check.sh` uses ports 18080/18443/18081 and the project name `realworld-check`, writes its throwaway secrets to `deploy/.env.check` (ignored, deleted on exit) and removes the stack and its volumes on exit.
- The image restores in locked mode from `.nuget-feed/` (the Eolent `.nupkg` files the host needs) through `nuget.config`'s source mapping; the lock files were rewritten against an empty packages folder.
- Licence lists: `site/THIRD-PARTY.md` (generated by `site/scripts/third-party.mjs`), `THIRD-PARTY-DOTNET.md` (generated by `scripts/third-party-dotnet.py`), `NOTICE` for the stylesheet and the avatar.

## What is left

- The grants are cached by the kernel for up to 30 s: a promotion or demotion takes effect within that time.
- The admin web project serves over plain http on `ADMIN_PORT` unless `ADMIN_ADDRESS` is a domain; a real deployment should put it behind TLS or a private network.
- The site's tag sidebar lists every tag; a long-lived database would want a cap with the newest tags kept.

## Status at the end of the run (RW9)

- `oracle` (13 Hurl files): green, also against the Compose stack (`deploy/check.sh`: green). `e2e` (12 Playwright files): 140 passed. `dev/conformance.sh`: 42 passed, 0 failed, 4 skipped (the `concurrency` capability and `hostSwitch`, by decision). `--manifests=check`: the manifest operations match the code.
- `dotnet build` with warnings as errors: clean. `dotnet test`: architecture 6, module 21, host 24 (the host tests need `dev/up.sh` running: HTTP against http://localhost:8000, psql in the `realworld-dev-db` container, fresh databases on port 54329, and the Production start-up tests run the host copy in their own output folder). `site/`: typecheck, 20 tests, build. `web/`: typecheck, 33 tests, build.
- The kernel already refuses a missing, short or development signing key outside Development (`OwnTokens.KeyProblems`); `ConduitStartupChecks` repeats that check (and refuses any key that says "development") and adds the bootstrap password, as the brief asks of the application's own start-up.
