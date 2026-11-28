I've built the whole application from the empty folder, and every suite of the stage passes. No step was skipped.

| Check | Result |
|---|---|
| `oracle` (all 13 Hurl files, with its own start and stop) | **13/13 green** |
| `e2e` (all 12 Playwright files, with its own start and stop) | **140 passed**, 0 failed (two full runs) |
| `dev/conformance.sh` (Eolent conformance suite against `/api/v1`) | 47 pass, 0 fail, 2 skipped (those two only run for deployments without a fixed tenant) |
| `deploy/check.sh` (Compose stack in Production, fresh secrets, ports 18080/18081/18443) | 13/13 Hurl green; stack and volumes removed afterwards |
| `dotnet build` (warnings as errors) | 0 warnings |
| `dotnet test` | architecture 6/6, module 21/21, integration 27/27 |
| `--manifests=check` | the manifest operations match the code |
| `site/` | typecheck, 18 vitest tests, build all pass |
| `web/` (admin) | typecheck, 29 vitest tests (including the three permission tests the brief asks for), build all pass |

The integration tests need `dev/up.sh` running; `NOTES.md` says so. There is no secret in any committed file. The only fixed values are development ones: the signing key and moderator password in `appsettings.Development.json`, the local database password, and the seed user's password.

**Deviations, all explained in `NOTES.md`:**
- The native `PATCH /api/v1/articles/{id}` keeps `If-Match`, because the conformance suite requires the 428/412 answers and the kernel won't let `.RetriesOnConflict()` sit on the same endpoint. The retry runs on the RealWorld `PUT` endpoints instead. When the retries run out, they answer 503 `{"errors":{"article":["is busy, try again"]}}` with `Retry-After`.
- Moderators also hold `Audit.AuditLogs.Read`, so the admin can show the audit log and the conformance suite's principal can read it.
- The "audited read" of accounts is an audit entry the module writes itself (an action named `read`), because this Eolent version refuses `auditReads` in a manifest.
- Slugs always end in a short unique suffix (`title-1a2b3c4d`). The conformance suite creates several articles with the same title at once, and a check-then-insert lost that race.

**What is left:** the admin screens were generated in a scratch copy of the application and copied in (see the first finding below), so they should be regenerated in place once the generator can do that. The admin cannot show which accounts are moderators, since the brief keeps that flag out of every record; only the audit log shows it.

**The three most expensive findings** (all in `FINDINGS.md`):
1. **Screens can't be added to an existing entity (~20 min).** `add_entity --ui` refuses an entity that already exists, but the brief's order makes the entities before the web project. I generated an identically named scratch application with `--ui` and copied only the screens. An option to generate screens for an existing entity would remove this.
2. **`TenancyOptions` is not an `IOptions` (~15 min).** `services.Configure<TenancyOptions>` compiles and silently does nothing, and every anonymous request answered `400 TenantRequired`. The fixed tenant only takes effect through `AddEolentTenancy(o => …)`, and neither the template nor the API reference says so.
3. **The manifest's `errors` and `localization` blocks have no example (~15 min).** Every module error code needs its message files, but neither the module template nor the docs show the shape. I copied it from the manifest embedded in the tenants module's DLL.

Configuring the conformance suite's two host principals cost about as much (~15 min).
