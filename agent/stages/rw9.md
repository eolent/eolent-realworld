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
