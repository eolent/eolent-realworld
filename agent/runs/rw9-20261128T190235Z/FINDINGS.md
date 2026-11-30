# FINDINGS

Where Eolent's generated code, the command line or MCP server, the templates or the documentation were not enough for this task: what I looked for, where, what I did
instead, and a guess of the minutes it cost. Newest last within each part; the three most expensive are marked **(top 3)**.

## Part RW1: accounts and tokens

1. **`eolent new` cannot create the application in the current folder.** The brief starts in an empty folder that is the application; `eolent new RealWorld` (and the MCP
   `new_application`) always makes `./RealWorld/`. `--dry-run` showed the underlying `dotnet new eolent-saas -n RealWorld --auth own`, so I ran that with `-o .` and then
   `eolent web add`. An `--output`/`--here` option would have made it one command. (5 min)
2. **`eolent module add` has none of `--no-create`, `--no-update`, `--delete` for its first entity**, which `eolent entity add` has. Account must not have a native create, so I removed
   the POST endpoint, its permission, the manifest row, the create form of the generated screen and two of its tests by hand. (15 min)
3. **Generated module tests break as soon as a store or service gains a member or a constructor parameter.** `AccountServiceTests`, `ArticleServiceTests`, `CommentServiceTests`
   implement the store interfaces in memory and construct the services; `ArticleStoreTests`/`CommentStoreTests` construct the stores. Every rule I added broke them; I deleted them
   and wrote integration tests against the running host instead. Nothing in the module's AGENTS.md says how to keep them alive while the use cases grow. (10 min)
4. **The manifest's `localization` block had to be guessed.** The localization spec says "`defaultCulture` ... and `localization.resources`" without the exact shape; my first try put
   `defaultCulture` at the top level and the loader answered `/defaultCulture: Boolean false json schema occurs`, which does not say where it belongs. `localization: { defaultCulture,
   resources }` worked. A sample manifest with `errors` and `localization` in the module template (or the schema in `search_docs`) would have answered it. (10 min)
5. **`AddEolentTenancy(options => options.FixedTenantId = ...)` does not reach `IOptions<TenancyOptions>`.** My bootstrap service asked for `IOptions<TenancyOptions>` and got
   no fixed tenant, so it skipped silently; I read `Tenants:Bootstrap:Id` from the configuration instead. The API reference does not say how the options are registered. (10 min)
6. **The retrying execution strategy forbids user transactions, and nothing says how a use case gets a serializable unit.** "Count the moderators and demote in one serializable
   transaction" (decision 7) failed at run time with `NpgsqlRetryingExecutionStrategy does not support user-initiated transactions`. I wrapped the work in
   `Database.CreateExecutionStrategy().ExecuteAsync(...)` with `BeginTransactionAsync(IsolationLevel.Serializable)` inside a store method, relying on the unit of work's commit
   joining the ambient transaction. A kernel helper (or a paragraph in docs/data-layer.md) for "check and change atomically" would have saved the detour. **(top 3)** (25 min)
7. **A module has no documented way to give a 404/403 a detail its own surface can read.** The RealWorld errors need the resource (`article`, `comment`, `profile`); I construct
   `new EolentException("Eolent.NotFound", 404, { resource = "article" })`, which the native problem details then also show as an extension member. (10 min)
8. **No audited read for module data.** Decision 6 asks for an audited read of other accounts' e-mail addresses; `AuditKind.Read` exists, but the only module-facing API is
   `IAuditTrail.RecordAction`, so the entries say `kind: action, action: read`. (5 min)
9. **The XML documentation is not where AGENTS.md says.** It points at `~/.nuget/packages/eolent.<name>/...`; in this environment `NUGET_PACKAGES` points elsewhere, and my first
   searches found older copies without `ConflictRetry` and `AddEolentOwnTokens`. `dotnet nuget locals global-packages -l` found the right folder. (5 min)

## Part RW2 to RW4

10. **The unit of work cannot be committed again after a failure, which made a "check, insert, retry on unique violation" use case impossible in one scope.** Concurrent creations of
    one title (the conformance suite runs its files in parallel) both passed "is the slug free?" and the second commit failed with `UniqueViolationException`; committing again with a
    new slug gives `A previous commit of this unit of work failed; discard it and start a new one`. I changed the design (the slug carries part of the id, so it is unique by
    construction). The kernel's `UniqueViolationException` itself is useful but undocumented in the module guide. **(top 3)** (25 min)
11. **No unbounded text type.** `--field body:string:required:65535` is refused ("from 1 to 4000 ... widen it in the validators and the model by hand"); I widened the article body and
    the comment body by hand. (5 min)
12. **`RetriesOnConflict` cannot be declared where the brief says.** Decision 9 wants `.RetriesOnConflict()` "where the operation is declared", but the generated native PATCH has
    `RequiresIfMatch()`, and the kernel forbids both on one endpoint (the conformance suite needs 428/412 on the PATCH). I declared it on the surface's `PUT`. (5 min)
13. **Join entities (follows, favorites, tags) have no generator option** (`entity add` always writes a versioned, audited entity with native endpoints); I wrote them by hand,
    including their EF model and idempotent inserts. (10 min)

## Part RW5: native surface, conformance, admin screens

14. **The second tenant and principals of the conformance suite.** AGENTS.md describes what to do (a development-only command calling `TenantProvisioner.EnsureAsync`, accounts of
    one's own, `--mint-token`), but nothing generates it; I wrote `--conformance-setup` and `dev/conformance.sh`. The first run after a fresh start then failed because the host's
    tenant directory caches tenants (10 s) and tenant B was not known yet; the script now waits for it. Which permissions the tenant principals need for the audit tests
    (`Audit.AuditLogs.Read`) I found by reading the module's embedded manifest out of the DLL, because `list_operations`/`get_manifest` only show the application's modules. **(top 3)** (35 min)
15. **The generated Remove button is gated by the permission of the operation.** `--delete-permission Moderate` would change the operation's permission too; the brief needs the
    operation on `Delete` (owner checked in the service) and the button on `Moderate`. The generated comment invites the edit; I changed `removePermission` by hand. (5 min)
16. **The web template's login path is `/api/v1/login` with a flat body**; this application signs in at `POST /api/users/login` with `{"user":{...}}`, so `session.ts` and its tests
    were edited. (5 min)
17. **`MapEolentAccess` and the RealWorld surface in the module's manifest test.** The test needs `MapEolentAccess("conduit")` (documented), and a test that maps the surface needs
    stubs for `IOwnTokenIssuer` and `AddEolentTenancy()` or minimal-API inference fails with "Failure to infer one or more parameters". (5 min)

## Part RW6 and RW7: the public site

18. **The kit's `AuthSession` implementations do not fit the RealWorld token contract.** `createPasswordSession` keeps the token in sessionStorage under its own key as JSON; the
    RealWorld contract (and the e2e files) need the raw JWT in `localStorage["jwtToken"]`. I implemented `AuthSession` myself and passed it to the kit's `AuthProvider`. A `storage`
    option exists, but not one for the raw-token format. (10 min)
19. **`createClientFor` throws the raw `TypeError` of `fetch` on a network failure** (documented only by the code); the site needs to tell "unreachable" from an HTTP error, so it checks
    `instanceof ApiError`. Fine once known. (5 min)

## Part RW8: Compose

20. **The deployment template's `Tenants__Bootstrap__Id: ${TENANT_ID:-}` clears a fixed tenant** configured in `appsettings.json` when `TENANT_ID` is empty, so a single-tenant
    application would lose `FixedTenantId`; I removed those overrides. (5 min)
21. **The web template has no `.dockerignore`.** `web/Dockerfile` runs `npm ci` and then `COPY . .`, which copies the developer's `node_modules` (native binaries of another OS) over the
    container's. I added `.dockerignore` files to `web/` and `site/` before building. (5 min)
22. **The image restore depends on nuget.org being fast.** The first `deploy/check.sh` build spent minutes on time-outs downloading `Microsoft.CodeAnalysis.*` (pulled in by the
    template's design-time `Microsoft.EntityFrameworkCore.Design` reference, which is in the locked restore of the image although it is not published). (not counted: waiting)
23. **`MessageFormat` 8.0.0**, a dependency of the Eolent kernel, declares no licence in its package, so the licence list cannot be completed from the restore alone. (5 min)
