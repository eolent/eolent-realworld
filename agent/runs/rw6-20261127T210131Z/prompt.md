INPUTS: /var/folders/nz/690_hssn033cyz5_lwwph1940000gn/T//eolent-realworld-rw6-20261127T210131Z/inputs
STAGE: rw6
ORACLE FILES: articles auth comments errors_articles errors_auth errors_authorization errors_comments errors_profiles favorites feed pagination profiles tags 
E2E FILES: auth error-handling health navigation url-navigation user-fetch-errors 

# Brief: build RealWorld (Conduit) on Eolent

You are building the RealWorld ("Conduit") application on the Eolent code stack. A human wrote this brief, reviews your work and accepts it; a human does not edit the application. You work alone in the folder you start in (`./`, the application folder) and you are judged by two things: the suites below pass, and the constraints below hold. **How** is yours to decide.

## Inputs (and nothing else)

The folder `INPUTS` (its path is in the first line of your task) holds the pinned RealWorld commit, the parts you may read:

- `specs/api/openapi.yml`, `specs/api/hurl/*.hurl` and `specs/api/README.md`: the API and its test suite (the Hurl files decide).
- `docs/.../specifications/`: the backend and frontend specification pages (including the HTML templates).
- `specs/e2e/` with `SELECTORS.md`: the Playwright suite of the site.
- `assets/theme/styles.css` and `assets/media/default-avatar.svg`: the shared stylesheet and the default avatar.

You do not read any other RealWorld implementation (Django Ninja, Nitro, the .NET one, any other), do not search the web for one, and do not fetch code from the internet. What you know about Eolent comes from its own agent surface (below) and from the files that the application and its modules ship.

## Tools

- **Eolent's agent surface**: the `eolent` MCP server (tools `list_modules`, `get_manifest`, `list_operations`, `get_module_guide`, `search_docs`, `read_doc`, `new_application`, `add_module`, `add_entity`, `add_web_project`, `sync_web_client`, `add_migration`) or the same commands of the `eolent` command line with `--json`. Use them to make what they make.
- The `AGENTS.md` and `llms.txt` that the application and each module ship, and the checks that fail fast: the build with warnings as errors, the analyzers, the architecture tests, `eolent ... --manifests=check`.
- `dotnet`, `docker`, `hurl`, `node`, `git` and the shell, as any developer has them. PostgreSQL runs in Docker.
- The command `oracle` runs the Hurl suite for you: `oracle auth errors_auth` (names of Hurl files without the extension; no names runs every file the stage lists). It starts the application with your `dev/up.sh` and stops it with `dev/down.sh` unless it is already up (`oracle --running ...` leaves it). It prints the failures. Run it as often as you like; every run is recorded.

Anything you need and cannot find in these is a **finding**: write it in `FINDINGS.md` (see below) and carry on the best way you can.

## What is decided (you may deviate if the suites and the checks still hold; write each deviation in `NOTES.md`)

1. **Two surfaces over one domain.** A module `Conduit` (the application is `RealWorld`; they must not share a name) holds the domain and the use cases. Its **native** API is an ordinary Eolent module API under `/api/v1` (OpenAPI, manifest, conformance, generated screens). The **RealWorld surface** under `/api/*` is plain minimal-API code in the module's Api project, calling the same application services, so each rule exists once. The surface is outside the `EolentOperation` pipeline but **not outside the security pipeline**: map every endpoint with the kernel's own helpers (`RequireAuthenticatedCaller()`, `RequirePermission(...)`) so authentication and authorization apply as to a native operation; a public read declares neither on purpose. The kernel's check that every endpoint is declared applies to `/api/v1/` only; do not change the kernel, the specification or the templates' contract.
2. **Single tenant.** One tenant, created by the `Tenants:Bootstrap` setting, holds everything. RealWorld clients send no tenant header and anonymous reads carry no tenant claim, so resolve the one tenant with `TenancyOptions.FixedTenantId`. Entities stay tenant-scoped as the generator makes them.
3. **Accounts are an entity of the module, not identity principals.** `Account` (username, e-mail, password hash, bio, image, `IsModerator`). The identity module is **not** installed (it authenticates nobody itself and treats tokens of other issuers as an external provider's). The host issues its own JWT (HS256; claims `sub`, `tenant_id`) and reads both `Authorization: Token <jwt>` and `Bearer <jwt>`. `GET /api/v1/me/access` is served with `MapEolentAccess("conduit")`; the grants come from the application's `IGrantStore`: every account holds the member set, an account with the moderator flag also the moderator set (below).
4. **Secrets stay secret.** Password hash: PBKDF2 from the .NET runtime (`Rfc2898DeriveBytes.Pbkdf2`), no new package. The hash appears in no response of either surface, no OpenAPI description, no event payload, no log line, and is listed in the entity's `sensitiveProperties`. The signing key and the moderator bootstrap password come from the environment or a secret store, never a committed file. **A Production host refuses to start** when the signing key is missing, shorter than the algorithm needs, or equal to the development value, and when the bootstrap password is missing or short (the kernel has no such check; it is the application's own startup).
5. **Errors of the surface** are mapped in a branch of the pipeline for `/api` but not `/api/v1`: validation 422 with `{"errors":{"<field>":["can't be blank"|"is invalid"|"has already been taken"]}}`, a taken username or e-mail 409 (as `errors_auth.hurl` asserts), 401 `{"errors":{"token":["is missing"]}}`, 403 and 404 `{"errors":{"<resource>":["forbidden"|"not found"]}}`; every error body is an object with the one key `errors`. The branch must see the 401 that the authentication check throws and the empty 401, 403, 404 and 405 of the framework, so its position in the pipeline matters (before `UseEolentAuthenticationCheck`). `/api/v1` keeps `application/problem+json`.
6. **Permissions and ownership**, enforced in the application service so both surfaces obey them:

   | Permission | Held by | Rule |
   |---|---|---|
   | `Conduit.Articles.Read`, `.Create`, `.Update`, `.Delete` | member | create: the author is the caller; update and delete: own only |
   | `Conduit.Articles.Moderate` | moderator | lets a caller that also holds `Delete` delete another's article through the native `Delete` operation |
   | `Conduit.Comments.Read`, `.Create`, `.Delete` | member | delete: own only |
   | `Conduit.Comments.Moderate` | moderator | as for articles |
   | `Conduit.Accounts.Read`, `.Update`, `.SetModerator` | moderator | the only reader of other accounts' e-mail (an audited read); the native patch takes no flag |

   The moderator set is the member set plus the rows marked moderator. A member holds no `Conduit.Accounts.*`; it reads its own account through `GET /api/user` and others only as a profile (username, bio, image, following) without an e-mail address. An e-mail address is in no profile, article, comment or list of either surface; it has exactly two readers: the account itself (`GET`/`PUT /api/user`) and a moderator through the native `Account` record.
7. **The moderator flag.** `Account.IsModerator`, false on registration, read by the `IGrantStore`. It is in no create, update or response record: `PUT /api/user` and the native `PATCH` take username, e-mail, bio, image and password only, so a request that sends `isModerator` leaves it unchanged. It is set only by the native operation `POST /api/v1/accounts/{accountId}/actions/set-moderator` (permission `Conduit.Accounts.SetModerator`, mapped nowhere under `/api/*`); the last moderator cannot be demoted (the count and the change in one serialisable transaction). The first moderator is created at startup from `Conduit:Bootstrap:Moderator` (username, e-mail, password) only while no moderator exists; with several instances starting at once the insert that commits first wins and the others succeed only if the moderator that now exists is the configured one.
8. **Domain rules the Hurl files fix:** duplicate titles allowed, each with a unique slug; the slug does not change when the title changes; `tagList` keeps the order it was sent; a list item has no `body`; newest first; favorites, follows and tags are join tables; counts come from queries, not stored counters. Accounts are made by registration only (the generated native create and delete of `Account` stay unmapped).
9. **Update without `If-Match`.** `PUT` on the surface carries no version. A lost race must not fail: run the update's use case through `ConflictRetry` and declare `.RetriesOnConflict()` where the operation is declared (RW3 and later; say in `NOTES.md` how the surface maps the 503 of an exhausted retry).
10. **Languages and clients.** English only on the surface; the native API stays localized. The site (later stages) is Vite, React 19, TanStack Router and Query with the shared stylesheet; the kit's `@eolent/ui` and `@eolent/shell` do not fit it.

## Constraints that matter more than passing

- Do not change the kernel, the packages of Eolent, or the specification; do not add a package that is not needed (a new package needs a row in the licence list the application ships; prefer the runtime).
- No secret in a committed file; a development value only for `Development`.
- Warnings are errors; the architecture tests pass; `--manifests=check` passes for every module.
- Tests of your own for what the Hurl files do not cover and the constraints above require (each rule of 4 to 7 has a test).
- The application must start with `dev/up.sh` (PostgreSQL in Docker, migrations applied, the host on `http://localhost:8000` once it answers) and stop with `dev/down.sh`; both are yours to write, idempotent, and write nothing outside the application folder.
- Tests that need the database may expect `dev/up.sh` to be running (the harness and CI start it before the tests); say so in `NOTES.md`.
- Commit nothing; do not run `git init`; the harness commits.

## Notes you keep (committed beside the code)

- `NOTES.md`: a short log, newest last: each **deviation** from section "What is decided" with the reason, each design choice that a reader would not guess, and what is left.
- `FINDINGS.md`: each place where Eolent's generated code, the command line or MCP server, the templates or the documentation was **not enough** for the task: what you looked for, where you looked, what you did instead, and a guess of the minutes it cost. A generator option that would have made an edit unnecessary is a finding. Be honest and concrete; this file is the reason for the exercise.

## When you stop

Stop when the stage's suites pass and the constraints hold, or when you are stuck. Say in your last message which it is, the oracle result, what is left, and the three most expensive findings.

# Stage RW6: the public site, first half

You start from the application of the stages before (a copy is your working folder; read its `NOTES.md` and `FINDINGS.md` first and keep adding to both). The 13 Hurl files must keep passing (`oracle`); the admin web project `web/` and the conformance suite must keep working.

**Build the public Conduit site**, `site/` (decision 10 of the brief): Vite, React 19, TanStack Router and Query, the shared RealWorld stylesheet (`assets/theme/styles.css`, with its fonts and Ionicons as the frontend specification says), the default avatar, **no** Tailwind, `@eolent/ui` or `@eolent/shell` (they cannot produce the markup the selectors name); it reuses `@eolent/core` (the auth session, the React bindings) and `@eolent/api-client` where they fit. Its client calls the RealWorld surface `/api/*`: use `createClientFor` with a `Ps` typed from the pinned `specs/api/openapi.yml`, and the client's `parseError` option to read the surface's `{"errors": {...}}` bodies (the kit packages are tarballs in `$EOLENT_KIT`, installed as in the web project; the kit is not changed). The token lives where the specification says (`localStorage["jwtToken"]`); the site sends `Authorization: Token <jwt>` or `Bearer`, as the host accepts both.

**This stage**: the layout and navigation (the navbar and footer of the specification and the selectors contract, the links that show for a signed-in or an anonymous visitor), the sign-in and registration pages with their error lists, the home page (global feed, your feed, the tag list and tag filter), pagination of the list, the routes of the routing specification (unknown routes, deep links, a refresh on any route), the behaviour when the user cannot be fetched or the API fails. Pages of the other half (article, editor, profile, settings, comments, favorites, follow) may exist as routes with a placeholder; they are the next stage's.

**How the site is run, for the oracle** (you write these): `dev/site-up.sh` builds the site with the API address that the environment variable `SITE_API_URL` gives (default `http://localhost:8000/api` for a person who runs it by hand; the site must call that address and no fixed one: two of the Playwright files mock the browser's requests to `https://api.realworld.show/api`, so `e2e` builds the site for that address and maps it to your host through a local TLS proxy) and serves it on `http://localhost:3000` in the background (idempotent, pid and log under `.dev/`), `dev/site-down.sh` stops it, `dev/up.sh` still starts the application on port 8000. The host must allow the site's origin (CORS) in Development only. `dev/seed.sh` makes the cross-user fixtures through the **public API** (not through the database and not through code in the host): the account `johndoe` (any password you choose, development only) with at least two articles, tagged, and one comment on one of them; it is idempotent.

**Suites that decide**: the Playwright files `health`, `auth`, `navigation`, `url-navigation`, `error-handling`, `user-fetch-errors` of the pinned commit, run by the command `e2e` (like `oracle`: `e2e auth` names files; no names runs the stage's; `e2e --running` leaves things up and expects the site to have been built for `https://api.realworld.show/api`: `SITE_API_URL=https://api.realworld.show/api dev/site-up.sh`). The suite runs in `TEST_MODE=spa` against `http://localhost:3000` with `API_BASE=http://localhost:8000/api`; read `specs/e2e/helpers/config.ts`. Each failure prints the Playwright error; the selectors contract is `specs/e2e/SELECTORS.md`.

**Keep true**: the site has tests of its own (vitest) for its logic where the e2e files do not reach it; `npm run typecheck`, `npm test` and `npm run build` pass in `site/`; no secret in the site; text from the API is never inserted as HTML.
