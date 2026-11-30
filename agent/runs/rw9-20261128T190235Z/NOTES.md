# NOTES

A short log, newest last: deviations from "What is decided" of the brief (with the reason), design choices a reader would not guess, and what is left. Stage RW9 built all eight
parts in one run from an empty folder; the sections follow the parts.

## Part RW1: accounts and tokens

- **Created with** `dotnet new eolent-saas -n RealWorld --auth own -o .` (the folder had to be the application; `eolent new` makes a subfolder, see FINDINGS), then `eolent web add`,
  then `eolent module add Conduit --entity Account ... --ui`, `eolent entity add Article ... --ui --delete`, `eolent entity add Comment ... --ui --delete --no-update`.
- **Accounts are made by registration only.** `module add` has no `--no-create`, so the native `POST /api/v1/accounts`, its permission `Conduit.Accounts.Create`, the generated
  create form and its tests were removed by hand. There is no native delete of an account.
- **Tokens:** `AddEolentOwnTokens` (HS256, `sub`, `tenant_id`, issuer `RealWorld`, lifetime one day). `Authorization: Token <jwt>` is read by a `JwtBearerEvents.OnMessageReceived`
  hook (`src/RealWorld.Host/TokenScheme.cs`); `Bearer` is the handler's own. The kernel already refuses a missing, short or `development-only-` key outside Development; the
  application's own startup adds the bootstrap moderator check (`BootstrapModeratorOptions.Problems`: username, e-mail address, password of at least 12 characters), which throws
  before `Build()`, naming the setting and never the value.
- **Single tenant:** `Tenants:Bootstrap` (enabled, fixed `Id`) is in `appsettings.json` (not a secret) and `TenancyOptions.FixedTenantId` is set from `Tenants:Bootstrap:Id`.
  The moderator bootstrap reads the same setting (it read `IOptions<TenancyOptions>` first and got nothing, see FINDINGS).
- **Grants:** `ConduitGrantStore` (module Infrastructure, registered by `ConduitModule` with `Replace`, so the host's template `OwnGrantStore` was deleted): every account of the
  tenant holds the member set, an account with `IsModerator` also the moderator set (`ConduitPermissions`). A principal that is no account holds nothing. The kernel caches
  effective permissions for 30 s (`AuthorizationOptions.CacheDuration`), so a promotion or demotion takes effect within 30 s.
- **Deviation: the moderator set also holds `Audit.AuditLogs.Read`.** Moderators read the audit log in the admin web project, and the conformance suite reads a tenant's audit log
  with its tenant principals. Members hold nothing of `Audit.*`.
- **Deviation (naming): the body of `set-moderator` is `{"moderator": true|false}`**, not `isModerator`, so that the OpenAPI description names no flag at all (decision 4 and the
  test "the OpenAPI description names neither the hash nor the flag"). It answers the `Account` record, which has no flag.
- **The last moderator** cannot be demoted (409 `Conduit.Accounts.LastModerator`): the count and the change run in one serializable transaction inside the provider's retrying
  execution strategy (`IAccountStore.InSerializableAsync`), which repeats the whole unit on a serialization failure (40001). Two concurrent demotions of the only two moderators end
  with one moderator: one request 200, the other 409 (integration test).
- **Bootstrap moderator:** a hosted service of the module, after the tenants' bootstrap, in the same serializable unit: created only while the tenant has no moderator. When the
  insert loses a race (unique username or e-mail address, or a serialization failure) it succeeds only if the moderator that exists now has the configured username and e-mail
  address, and fails otherwise.
- **Hash:** PBKDF2-HMAC-SHA512, 210 000 iterations, 16-byte salt, stored as `pbkdf2-sha512$iterations$salt$hash` (`PasswordHasher`, runtime only). `passwordHash` is listed in
  `sensitiveProperties`; the audit log records it as `{"path":"/passwordHash","redacted":true}` (it also redacts names ending in `hash` by itself). A login with an unknown
  address still runs one PBKDF2 so that the time does not tell whether the address exists.
- **Errors of the surface** (`RealWorldErrors`, branch `/api` but not `/api/v1`, placed right after `UseEolentProblemDetails` and before routing and the authentication check):
  the branch buffers the response of a surface request, maps every exception, and rewrites any 4xx/5xx that is empty or `application/problem+json` (the authentication check's
  401, the framework's empty 401/403/404/405). Validation 422 (`Eolent.Validation.Required` → `can't be blank`, any other item → `is invalid`; the field is the first segment of the
  item's pointer or the parameter), a taken username or address 409 `has already been taken`, a login 401 `{"errors":{"credentials":["invalid"]}}`, every other 401
  `{"errors":{"token":["is missing"]}}`, 403/404 `{"errors":{"<resource>":["forbidden"|"not found"]}}` where the resource is the `resource` argument of the exception
  (`ConduitErrors.NotFound("article")`) or, for responses of the pipeline, the collection named by the path (`/comments/` → `comment`), 405 `{"errors":{"method":["not allowed"]}}`,
  a 400 of the framework (unreadable JSON) 422 `{"errors":{"body":["is invalid"]}}`, 503 `{"errors":{"server":["unavailable"]}}` with `Retry-After`, 500
  `{"errors":{"server":["internal error"]}}` (logged). CORS headers of the pipeline are kept.
- **Validation details:** e-mail format is `MailAddress` plus "one `@`, a dot in the domain"; passwords 8 to 256 characters (NIST); an empty or null `bio`/`image` is stored as null;
  a null or empty `username`, `email` or `password` is 422.
- **Audited read:** the native `GET /api/v1/accounts` and `GET /api/v1/accounts/{id}` (moderators only) record an audit entry `action: read` per account shown, through
  `IAuditTrail.RecordAction` (the kernel has no "read" entry for a module, see FINDINGS).
- **`dev/up.sh`** runs PostgreSQL in Docker (`realworld-dev-postgres`, port 54329 on 127.0.0.1) and the host from its Debug build in Development on port 8000 (pid and log in
  `.dev/`); the host applies the migrations at start. **`dev/down.sh` removes the database container**, so every `up` starts from an empty database (the e2e seed and the tests make
  what they need).

## Part RW2: profiles and follows

- `Follow` is a join entity (key follower+followee, tenant-scoped, unaudited, no native endpoint). Follow and unfollow are idempotent; a concurrent insert of the same pair is
  taken as success (the store re-reads after a unique violation).
- Following oneself is 422 `{"errors":{"username":["is invalid"]}}`; an unknown account is 404 `profile`.

## Part RW3: articles, tags and the feed

- **Deviation: the slug always ends with a fragment of the article's id** (`hello-world-1a2b3c4d5e6f`). Checking "is the slug taken" before the insert lets two concurrent creations
  of the same title both pass, and the unit of work cannot be committed again after the unique index refuses the first commit (see FINDINGS), so a retry would need a new scope.
  A slug made unique by construction needs neither; duplicate titles get different slugs (`errors_articles.hurl`), and the slug never changes with the title.
- `ArticleTag` (own id, position, tag) keeps the order the tags were sent; repeats and blank tags are dropped. Favorites and tags are join tables; `favoritesCount` is a count of
  rows; the list is newest first (`createdAt`, then id).
- **Update without `If-Match`:** `PUT /api/articles/{slug}` runs its whole use case (load, owner check, change, commit) through `ConflictRetry` (a new scope per attempt) and the
  endpoint declares `.RetriesOnConflict()`. **Deviation:** the native `PATCH /api/v1/articles/{id}` keeps `RequiresIfMatch()` (the conformance suite checks 428/412 on it, and the kernel
  refuses `RetriesOnConflict` and `RequiresIfMatch` on one endpoint), so `.RetriesOnConflict()` is declared on the surface's `PUT`, where the operation without a precondition is.
  **When the retries are used up** the kernel throws `503 Eolent.Unavailable`; the surface answers `503 {"errors":{"server":["unavailable"]}}` with `Retry-After: 1`.
- Ownership is in `ArticleService`: create sets the author to the caller; update is the author's only on both surfaces; delete is the author's, or (native `DELETE` only) a caller
  that holds `Conduit.Articles.Moderate`. On the surface a moderator cannot delete another's article: the surface has no moderation (decision 6 names the native operation).
- The native records carry `slug` and `authorId` (read-only); the native create takes title, description and body (no tags).
- List: `limit` default 20, at most 100; a non-numeric or negative `limit`/`offset` is 422. `GET /api/tags` lists every tag in use, the most used first.

## Part RW4: comments and favorites

- **The comment id of the surface is an integer**: `Comment.Number`, from the kernel's gap-free sequence (`IRequiresNumber`, sequence `conduit.comment` per tenant, created on the
  first comment with `ISequenceAdmin.EnsureAsync`). The native record has its UUID `id` and the `number`. The list is newest first.
- Deleting an article removes its comments (each audited), favorites and tags in the same unit of work; the foreign keys also cascade.
- Favorite and unfavorite are idempotent; ten concurrent favorites of one article by one account leave one row and ten 200s (integration test).
- `errors_comments.hurl`: a comment id that is not a number names nothing (404 `comment`).

## Part RW5: the native surface and the admin screens

- `--manifests=check` passes; `/openapi/v1.json` lists the native operations of Account, Article and Comment and nothing under `/api/` that is not `/api/v1/`.
- **Conformance:** `dev/conformance.sh` (fixtures `dev/conformance.fixtures.json`, fixed tenant A = the one tenant). The suite needs a second tenant and principals:
  `--conformance-setup` (a development-only command of the host, refused outside Development, no endpoint) creates tenant B with `TenantProvisioner.EnsureAsync` and one account in
  each tenant (both moderators, so each may read its own audit log); the tokens come from the kernel's `--mint-token`. `tenantALimited` is a principal of tenant A that is no
  account (it holds nothing); `host` is a host principal (holds nothing). **`hostSwitch` is not provided**: this application has no host operators, so the 4 tests that need it are
  skipped (45 pass, 0 fail, 4 skipped). The script waits until the host's tenant directory (cached for a few seconds) knows tenant B.
- Fixtures decisions: the resource is `/api/v1/articles` (`createBody` title/description/body, `updateBody` a new title, permission `Conduit.Articles.Create`, sort `createdAt`).
  Nothing in the application was changed for the suite except the slug (above), which the suite's parallel creations of one title exposed.
- **Admin web project:** the kit tarballs are in `web/kit/` (relative `file:` references, as AGENTS.md says). Its sign-in (`web/src/session.ts`, the kit's `createPasswordSession`)
  logs in through `POST /api/users/login` and reads `{"user":{"token",...}}`. The generated Remove buttons of Article and Comment are gated by `Conduit.*.Moderate` (`removePermission`
  in `article.tsx` and `comment.tsx`), never by `Delete`; tests: a member (with Delete) sees no Remove even on its own row, a moderator sees it on every row, a member has no
  Account screen or menu entry. The Account screen has no create form. Vite's dev proxy points at port 8000.

## Part RW6 and RW7: the public site

- `site/`: Vite, React 19, TanStack Router (code routes; plain-text query strings, `parseSearch`/`stringifySearch`, so the addresses are exactly `/?feed=following&page=2`) and
  TanStack Query (no retries, so a failure shows at once), the shared stylesheet and the default avatar from the RealWorld inputs. The client is `createClientFor` typed from the
  pinned `specs/api/openapi.yml` (`site/openapi/realworld.yml`, `npm run api:generate`) with a `parseError` that reads `{"errors":{...}}` into one message per line.
- **`AuthSession` of its own** (`site/src/auth/session.ts`) over `localStorage["jwtToken"]`: the kit's password session keeps its token in sessionStorage under its own key, which
  the RealWorld contract (and the e2e files that set `jwtToken`) do not allow. It is given to the kit's `AuthProvider`. States: `loading`, `authenticated`, `unauthenticated` (no
  token, or a 4xx on `GET /api/user`: the token is dropped), `unavailable` (5xx, network failure, unreadable or empty answer: the token is kept, the navbar shows "Connecting…" and a
  Reconnect button). `window.__conduit_debug__` reads the same state.
- **No third-party request:** the `ion-*` icon classes are drawn with characters (`site/public/icons.css`) and the fonts fall back to local families; the specification allows icons of
  one's own, and a page that waits for a CDN stylesheet would hang an offline test.
- **Text from the API is never HTML:** article bodies go through a small Markdown renderer of the site's own (`site/src/markdown.tsx`) that builds React elements (headings,
  paragraphs, lists, code, emphasis, links with http/https/mailto/relative targets only); images in Markdown are not rendered. Avatars are used only when they are `http(s)` addresses
  without quotes or spaces, else the default avatar; in lists an image that fails to load gives way to the default avatar.
- The comment prompt for an anonymous reader links to `/login?from=...` and `/register?from=...` (the navbar keeps the plain `/login`, which the e2e files expect to be unique); the
  sign-in returns to `from` when it is a path of the site.
- A profile that cannot be read shows `.profile-page` without `.user-info` (the e2e files select `.profile-page, .user-info` in strict mode).
- `dev/site-up.sh` builds with `VITE_API_URL=$SITE_API_URL` and serves `dist/` with `vite preview` on port 3000 (pid and log in `.dev/`); `dev/site-down.sh` stops it.
  `dev/seed.sh` makes `johndoe` (two tagged articles, a comment) and `janedoe` (one article, so the global feed has two authors) through the public API; the password is a development
  value (`SEED_PASSWORD` overrides it).
- CORS: `http://localhost:3000` (setting `Cors:Origins`) in Development only; the Compose stack serves the site and `/api` from one address.

## Part RW8: the stack in Compose, and the README

- `deploy/compose.yaml`: `postgres`, `migrate` (the host image with `--migrate`, as the template does), `host` (Production), `site` (Caddy with the built site, `/api` and `/openapi` to
  the host; port 80/443) and `admin` (the admin web project, port 8081). The template's `Tenants__Bootstrap__*` overrides were removed: the one tenant and its fixed id are in
  `appsettings.json`, and an empty `TENANT_ID` would have cleared the fixed tenant. Secrets (`POSTGRES_PASSWORD`, `TOKENS_SIGNINGKEY`, `MODERATOR_PASSWORD`) come from
  `deploy/.env` (not committed); `${VAR:?}` makes `docker compose` refuse to start without them, and the host refuses a short or development key and a short password.
- `deploy/check.sh` generates throwaway secrets into `deploy/.env.check` (deleted at the end), builds and starts the stack as project `realworld-check` on ports 18080/18443/18081,
  waits for `/api/tags` and `/`, runs `HOST=http://localhost:18080 oracle --running`, and always runs `docker compose down -v`.
- The image build needs the Eolent packages: `.nuget-feed/` holds the 21 `Eolent.*` packages the host restores, `nuget.config` maps `Eolent.*` to it, and the lock files were
  written against an empty packages folder. `web/` and `site/` got a `.dockerignore` (the template's `web/Dockerfile` copies the folder after `npm ci`, which would bring macOS
  `node_modules` into the Linux build).

## Tests and what they need

- `dotnet test tests/RealWorld.Conduit.Tests` and `tests/RealWorld.Architecture.Tests` need nothing running.
- **`dotnet test tests/RealWorld.Integration.Tests` expects `dev/up.sh` to be running** (it calls `http://localhost:8000`, reads the database with `docker exec realworld-dev-postgres
  psql`, starts host processes of its own from the Debug build, and creates and drops a scratch database for the concurrent bootstrap). Each rule of decisions 4 to 7 has a test there.
- `cd site && npm test` and `cd web && npm test` need nothing running.

## What is left

- No `hostSwitch` principal for the conformance suite (no host operators in this application).
- `MessageFormat` 8.0.0 (a dependency of the Eolent kernel) declares no licence in its package; `THIRD-PARTY.md` says so.
- The admin web project reads the moderator's permissions from the 30 s permission cache: a promotion shows in the admin after at most 30 s.
