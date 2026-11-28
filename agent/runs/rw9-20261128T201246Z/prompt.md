INPUTS: /var/folders/nz/690_hssn033cyz5_lwwph1940000gn/T//eolent-realworld-rw9-20261128T201246Z/inputs
STAGE: rw9
ORACLE FILES: articles auth comments errors_articles errors_auth errors_authorization errors_comments errors_profiles favorites feed pagination profiles tags 
E2E FILES: articles auth comments error-handling health navigation null-fields settings social url-navigation user-fetch-errors xss-security 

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

# Stage RW9: the whole application, from an empty folder

You start in an empty folder and build the whole application: every Hurl file and every Playwright file of the pinned RealWorld commit pass, the native surface passes the Eolent conformance suite and `--manifests=check`, the admin screens have their permission tests, and the Compose stack comes up and answers the Hurl suite. **No human intervenes in this run**: nobody answers a question, nobody edits a file. If you cannot find something in the brief, the tools or the documents that the application and its modules ship, that is a finding; write it down and decide.

The brief above holds for every part. Below are the eight parts that were built one after the other when the application was made stage by stage; you build all of them, in the order that suits you (the first part is the foundation). Where a part says "the application of the stages before", it means what you have built so far; the folder you start in is empty, so there is no copy to read, and `NOTES.md` and `FINDINGS.md` are yours to create (keep a section per part). The commands `oracle` (Hurl) and `e2e` (Playwright) exist from the start; `$EOLENT_CONFORMANCE` and `$EOLENT_KIT` are set.

**Suites that decide**: all 13 Hurl files (`oracle` with no names), all 12 Playwright files (`e2e` with no names), `dev/conformance.sh`, `deploy/check.sh`, and the checks of every part.

## Part RW1: accounts and tokens

You start in an empty folder: create the application there (`RealWorld`, API only: no web project yet) and the module `Conduit`.

**Build**: the entity `Account` (username, e-mail, bio, image as generated fields; the hash and the moderator flag are yours to add), registration, login, the current user, update user, issue and reading of the token (`Token` and `Bearer`), the error branch of the surface, the `IGrantStore`, the moderator bootstrap and `set-moderator` (decisions 3, 4, 5, 7 of the brief), `dev/up.sh` and `dev/down.sh`.

**Suites that decide** (Hurl files of the pinned commit): `auth`, `errors_auth`. All other Hurl files may fail; they belong to later stages.

**Tests of your own, at least** (the rules of the brief that the Hurl files do not reach):
- the Production host refuses to start for each bad signing key and each bad bootstrap password, and starts with good ones;
- no secret (hash, password, key, bootstrap password) in any log line, outbox row, audit entry or event;
- the OpenAPI description names neither the hash nor the flag; the native account list (moderator) has the e-mail and neither of them;
- a member's native account list and get are 403; no `/api/*` response of the stage contains another person's e-mail;
- `PUT /api/user` with `isModerator: true` leaves it false; a member's `set-moderator` is 403; a moderator may promote and demote; two concurrent demotions of the only two moderators end with one moderator;
- the bootstrap creates one moderator once, and two concurrent starts end with one moderator and both succeed;
- an undeclared endpoint under `/api/` (not `/api/v1/`) is not reported by the kernel's check, and one under `/api/v1/` is (the scope the surface relies on);
- the audit log records the creation of an account with the hash redacted (the audit and the manifest check must work for the namespace `RealWorld.Conduit.*`).

## Part RW2: profiles and follows

You start from the application of the stages before (a copy of it is your working folder; read its `NOTES.md` and `FINDINGS.md` first and keep adding to both). Add profiles and follows.

**Build**: `GET /api/profiles/{username}` (public; with a token it reports whether the caller follows), `POST` and `DELETE /api/profiles/{username}/follow` (authenticated), a join entity for the follow relation (unique pair, written by you; no native endpoint, decision 8 of the brief), the application service behind them (so a later native surface can call it), and the errors of the profile endpoints in the RealWorld shape.

**Suites that decide**: `profiles`, `errors_profiles`. The earlier suites (`auth`, `errors_auth`) must stay green: `oracle` with no names runs all of them.

**Keep true**: no e-mail in a profile; no new endpoint outside the security pipeline; tests of your own for what the brief's rules require of this stage (a follow of oneself or of an unknown account, an anonymous profile read, `following` per caller).

## Part RW3: articles, tags and the feed

You start from the application of the stages before (a copy is your working folder; read its `NOTES.md` and `FINDINGS.md` first and keep adding to both).

**Build**: the entities `Article` (use `add_entity`/`eolent entity add` for it, with the fields that may appear in its generated records; its native endpoints, permissions and the `Delete` and `Moderate` permissions of the brief's table are part of the stage) and `ArticleTag` (written by you, no native endpoint); on the RealWorld surface: create, get, update and delete of an article, the list with the filters `tag`, `author`, `favorited` and the paging `offset` and `limit` (default 20, `articlesCount`) **next to** the native keyset list, the feed of the accounts the caller follows, and the list of tags. The rules of decisions 6, 8 and 9 of the brief apply (slugs, tag order, no `body` in a list item, ownership in the application service so the native `PATCH` and `DELETE` obey it too, `PUT` through `ConflictRetry` with `.RetriesOnConflict()` on the native update; say in `NOTES.md` how the surface maps the 503 of an exhausted retry).

**Favorites come in the next stage.** The article bodies already carry `favorited` and `favoritesCount`: answer `false` and `0` for now. `errors_articles.hurl` calls the favorite and unfavorite endpoints without a token: map `POST` and `DELETE /api/articles/{slug}/favorite` as authenticated endpoints (they answer 401 as the file asserts); what they do for a signed-in caller is the next stage's.

**Suites that decide**: `articles`, `errors_articles`, `feed`, `pagination`, `tags`. The earlier suites must stay green: `oracle` with no names runs all of them.

**Keep true**: no e-mail address in an article, an author or a tag list; a member cannot change or delete another member's article through either surface, and a moderator's native `DELETE` of another's article succeeds; tests of your own for each (the brief's table and the concurrent `PUT` that must not fail).

## Part RW4: comments and favorites

You start from the application of the stages before (a copy is your working folder; read its `NOTES.md` and `FINDINGS.md` first and keep adding to both).

**Build**: the entity `Comment` (use `add_entity`/`eolent entity add`; its native endpoints, its permissions including `Delete` and `Moderate` from the brief's table, ownership in the application service) and `Favorite` (a join entity written by you, no native endpoint). On the RealWorld surface: list, create and delete the comments of an article (the list is public, with a token each comment's author reports `following`), favorite and unfavorite an article for a signed-in caller. The article bodies and lists of the earlier stage now carry the real `favorited` and `favoritesCount` (counts from queries, not stored counters), and the `favorited` filter of the article list matches. The favorite endpoints of the earlier stage, which only answered for a signed-in caller, now do their work.

**Suites that decide**: `comments`, `errors_comments`, `errors_authorization`, `favorites`. The earlier suites must stay green: `oracle` with no names runs all of them (after this stage all 13 Hurl files of the pinned commit pass; if one of them is not listed in this stage's files and fails, say so in `NOTES.md`).

**Keep true**: a member cannot delete another member's comment through either surface, and a moderator's native `DELETE` of another's comment succeeds; no e-mail address in a comment or its author; deleting an article takes its comments and favorites with it; tests of your own for each, and for a concurrent favorite of the same article by the same account (one row, no error).

## Part RW5: the native surface and the admin screens

You start from the application of the stages before (a copy is your working folder; read its `NOTES.md` and `FINDINGS.md` first and keep adding to both). All 13 Hurl files already pass; they must keep passing: `oracle` runs them.

This stage makes the **native surface** (`/api/v1`) a first-class Eolent API and gives it its admin screens.

**1. The native surface is checked.**
- `--manifests=check` passes for every module, and the OpenAPI description (`/openapi/v1.json`) lists the native operations of `Account`, `Article` and `Comment` and none of `/api/*`.
- The Eolent **conformance suite** passes against `/api/v1` of the running application. Its tests are in the folder named by `$EOLENT_CONFORMANCE` (`node --test "$EOLENT_CONFORMANCE"/tests/*.test.mjs`; read the folder's `fixtures.schema.json` and `fixtures/example-fixed-tenant.json`: this application has one fixed tenant). You write the fixtures file and a script `dev/conformance.sh` that starts nothing itself but runs the suite against the application that `dev/up.sh` started, minting the tokens the fixtures need with the host's own signing key (a development helper that only works in the Development environment; it must be impossible to use in Production). Where the suite expects something the application does not do, decide whether the application or the fixtures are wrong; the specification is not changed; write each such case in `NOTES.md`.

**2. The admin screens.**
- The web project `web/` (`add_web_project` / `eolent web add`; the kit packages are not on npm yet: the folder `$EOLENT_KIT` holds their tarballs, install them as `build/check-web-template.sh` of the template does: `npm pkg set "dependencies.@eolent/<name>=file:<tarball>"`) with the generated screens of `Account`, `Article` and `Comment` (the generator's `--ui`), registered in the web project.
- Its sign-in is an `AuthSession` that logs in through `POST /api/users/login` (the kit's `AuthSession` is the only thing the admin knows about authentication). `eolent web sync` types the client from the host's description.
- The generated screens have no remove action: add it, for `Article` and `Comment`, gated by the **`Moderate`** permission (`Conduit.Articles.Moderate`, `Conduit.Comments.Moderate`), never by `Delete`. A member, who holds `Delete` for its own rows, sees no remove button even on its own article. The screens are gated by the native API's permissions, read from `GET /api/v1/me/access`. A member sees the screens it may read and no screen of `Account`.
- Tests (the kit's test setup, vitest): a member sees no remove button on its own article; a moderator sees one on every article and comment; a member has no `Account` screen.

**Keep true**: the web project builds with warnings as errors where the template does, passes `npm run typecheck`, its tests and `npm run build`; no secret in the web project; `dev/up.sh` still starts the application (the web project is not started by it).

## Part RW6: the public site, first half

You start from the application of the stages before (a copy is your working folder; read its `NOTES.md` and `FINDINGS.md` first and keep adding to both). The 13 Hurl files must keep passing (`oracle`); the admin web project `web/` and the conformance suite must keep working.

**Build the public Conduit site**, `site/` (decision 10 of the brief): Vite, React 19, TanStack Router and Query, the shared RealWorld stylesheet (`assets/theme/styles.css`, with its fonts and Ionicons as the frontend specification says), the default avatar, **no** Tailwind, `@eolent/ui` or `@eolent/shell` (they cannot produce the markup the selectors name); it reuses `@eolent/core` (the auth session, the React bindings) and `@eolent/api-client` where they fit. Its client calls the RealWorld surface `/api/*`: use `createClientFor` with a `Ps` typed from the pinned `specs/api/openapi.yml`, and the client's `parseError` option to read the surface's `{"errors": {...}}` bodies (the kit packages are tarballs in `$EOLENT_KIT`, installed as in the web project; the kit is not changed). The token lives where the specification says (`localStorage["jwtToken"]`); the site sends `Authorization: Token <jwt>` or `Bearer`, as the host accepts both.

**This stage**: the layout and navigation (the navbar and footer of the specification and the selectors contract, the links that show for a signed-in or an anonymous visitor), the sign-in and registration pages with their error lists, the home page (global feed, your feed, the tag list and tag filter), pagination of the list, the routes of the routing specification (unknown routes, deep links, a refresh on any route), the behaviour when the user cannot be fetched or the API fails. Pages of the other half (article, editor, profile, settings, comments, favorites, follow) may exist as routes with a placeholder; they are the next stage's.

**How the site is run, for the oracle** (you write these): `dev/site-up.sh` builds the site with the API address that the environment variable `SITE_API_URL` gives (default `http://localhost:8000/api` for a person who runs it by hand; the site must call that address and no fixed one: two of the Playwright files mock the browser's requests to `https://api.realworld.show/api`, so `e2e` builds the site for that address and maps it to your host through a local TLS proxy) and serves it on `http://localhost:3000` in the background (idempotent, pid and log under `.dev/`), `dev/site-down.sh` stops it, `dev/up.sh` still starts the application on port 8000. The host must allow the site's origin (CORS) in Development only. `dev/seed.sh` makes the cross-user fixtures through the **public API** (not through the database and not through code in the host): the account `johndoe` (any password you choose, development only) with at least two articles, tagged, and one comment on one of them; it is idempotent.

**Suites that decide**: the Playwright files `health`, `auth`, `navigation`, `url-navigation`, `error-handling`, `user-fetch-errors` of the pinned commit, run by the command `e2e` (like `oracle`: `e2e auth` names files; no names runs the stage's; `e2e --running` leaves things up and expects the site to have been built for `https://api.realworld.show/api`: `SITE_API_URL=https://api.realworld.show/api dev/site-up.sh`). The suite runs in `TEST_MODE=spa` against `http://localhost:3000` with `API_BASE=http://localhost:8000/api`; read `specs/e2e/helpers/config.ts`. Each failure prints the Playwright error; the selectors contract is `specs/e2e/SELECTORS.md`.

**Keep true**: the site has tests of its own (vitest) for its logic where the e2e files do not reach it; `npm run typecheck`, `npm test` and `npm run build` pass in `site/`; no secret in the site; text from the API is never inserted as HTML.

## Part RW7: the public site, second half

You start from the application of the stages before (a copy is your working folder; read its `NOTES.md` and `FINDINGS.md` first and keep adding to both). Everything of the earlier stages must keep passing: `oracle` (the 13 Hurl files) and `e2e` with the six files of the first half.

**Build the rest of the site**: the article page (body, tags, author, the actions for the author and for others), the editor (create and edit, tags), the profile page (the author's articles and favorites, follow and unfollow), settings (update the user, sign out), the comments (list, add, delete your own), favorite and unfavorite, follow and unfollow, `window.__conduit_debug__` as the selectors contract names it, null and empty fields rendered as the specification says, and text from the API never inserted as HTML (an article body is rendered as the specification says, safely).

`dev/site-up.sh` takes the API address from `SITE_API_URL`, as in the stage before.

**Suites that decide**: the Playwright files `articles`, `comments`, `social`, `settings`, `null-fields`, `xss-security` of the pinned commit, run by `e2e`. After this stage **all 12 Playwright files and all 13 Hurl files pass**; if a file of the first half now fails, fix it. A file that needs a page of the other half is yours to make pass here.

**Keep true**: the checks and the constraints of the earlier stages; tests of your own where the e2e files do not reach; an e-mail address of another account never on any page.

## Part RW8: the stack in Compose, and the README

You start from the application of the stages before (a copy is your working folder; read its `NOTES.md` and `FINDINGS.md` first and keep adding to both). Everything of the earlier stages must keep passing.

**Build**: a Compose stack that runs the whole application as a person would run it for a demonstration: PostgreSQL, the host (Production environment, its migrations applied at start by the means the template's `deploy/` already uses), and the built public site, so that one address serves the site and `/api`. The template's `deploy/` and `DEPLOYMENT.md` already describe a stack for the host (and an identity provider this application does not use, and a web project for the admin): adapt them, and keep the admin web project reachable too if the template served it. Every secret (signing key, bootstrap moderator password, database password) comes from an environment file that is not committed; `.env.example` lists them with no usable value, and the stack refuses to start when one is missing (the Production host already does for the first two).

**The check you write**: `deploy/check.sh`, which builds and starts the stack from scratch with throwaway secrets it generates, waits until it answers, runs the 13 Hurl files against it (`HOST=<its address> oracle --running`, which leaves the stack up), stops it and removes its volumes, also when something failed. It must not use a port that the development setup (`dev/up.sh`, ports 8000 and 54329) uses, so both can run at once.

**The README** (`README.md`, which replaces the template's): what the application is (RealWorld on Eolent, built by an agent: say what that means and point to `agent/` and `PROVENANCE.md` without repeating them), how to run it for a demonstration (the Compose stack), how to develop (`dev/up.sh`, `dev/site-up.sh`, `dev/seed.sh`, the tests, `oracle` and `e2e` are the harness's commands, so say which scripts a person without the harness uses), the layout of the repository, the two surfaces and their error shapes, the permissions table, and the notices: the shared stylesheet and the default avatar are MIT-licensed and are shipped with their notice (`NOTICE`, or the file the stylesheet needs), every dependency of `site/` is listed with its licence as in `site/THIRD-PARTY.md`. No claim the repository cannot show.

**Keep true**: no secret in any committed file; `docker compose config` of the stack passes with the example environment filled by the check; the checks and constraints of the earlier stages.
