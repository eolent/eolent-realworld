# Findings

**The three most expensive** (about 25, 20 and 20 minutes): the first entity of a module cannot leave out its native create or get its screens later (`module add` has neither `--no-create` nor a way to generate screens for an existing entity), which cost a redo of the module and hand removal of the create form and its tests; a module error code with a 409 (no platform conflict code, the `errors`/`localization` manifest blocks and the embedded resources' `LogicalName` learned from error messages and the schema inside `Eolent.Kernel.dll`); and the deployment and conformance glue the template leaves to the application (a Compose stack with one public service chosen by a profile, no conformance helper for a host with its own tokens, fixtures that assume `If-Match` on the one collection).

Where Eolent's generated code, command line, MCP server, templates or documents were not enough for building RealWorld (Conduit). Each: what I looked for, where, what I did instead, a guess of the minutes it cost. Newest last within each part.

## Part RW1: accounts and tokens

- **`new_application` writes into a subfolder, not the folder it is run in.** The brief's application folder is `./`; `eolent new RealWorld` (MCP `new_application`) created `./RealWorld/`. There is no `--output .` / "in place" option in the tool or the CLI help. I moved the files up by hand (dot files included). ~3 min.
- **`module add` has no `--no-create`, `--delete` or `--delete-permission`** (only `entity add` has them). The first entity of a module (`Account`, made by registration only, decision 8) therefore gets a native `POST /api/v1/accounts`, its `Create` permission, a create form and a menu entry that must all be removed by hand. I had first run `module add` without `--ui`, then found that the screens of the first entity can only come from `module add --ui` (there is no "screens for an existing entity" command), so I deleted the module, reverted the host wiring by hand, created `web/` and ran `module add --ui` again. ~10 min.
- **No unbounded text field.** `entity add` refuses a string length above 4000 ("there is no unbounded text type yet"); an article body has no natural limit. I gave 4000 and widened the validators and the model by hand. ~3 min.
- **`auditReads` is in the manifest schema but the host refuses it.** I set `auditReads: true` on `Account` (decision 6 calls the moderator's read of an e-mail "an audited read"); the first `dotnet ef` run failed with "entity Account sets auditReads, which this host does not support". The message itself said what to do instead (`IAuditTrail.RecordAction` and a commit in the read), which I did in `AccountService.ReadAuditedAsync`/`ListAuditedAsync`. A good message; the gap is that the schema, the spec and `search_docs` present the property as usable. ~10 min.
- **Module localization files need a `LogicalName`.** `localization.resources: ["i18n/en.json"]` with `<EmbeddedResource Include="i18n/*.json" />` fails ("not embedded ... add it as an EmbeddedResource with the manifest path as its LogicalName"). Nothing in the module template or its AGENTS.md shows a module with its own error codes and messages; the error message was clear. ~5 min.
- **No platform error code for a conflict (409).** A taken username needs a module code; that pulls in the manifest `errors` block, a `localization` block and resource files, none of which the template has an example of. I extracted the manifest schema from `Eolent.Kernel.dll` to learn the `errors`/`localization` shape (the schema is not in the documents the MCP server searches). ~15 min.
- **`IGrantStore` from the module needs the tenant of the question, not the request.** Nothing says how a grant store over a tenant-scoped table should query; I used `AmbientTenantContext.Use(tenantId)` in a new scope (no `IgnoreQueryFilters`, which the Infrastructure layer bans). A sentence in `OwnGrantStore`'s comment would have saved the search. ~5 min.
- **The generated service tests are tied to the generated store interfaces**: the first new store method breaks every generated `*ServiceTests` fake. I deleted them and wrote tests over the real stores on the in-memory provider. ~5 min.
- **The kernel's API reference covers the kernel only.** The tenants module's `TenantProvisioner` (needed for the conformance suite's tenant B) and the audit/tenants bootstrap options are documented only in the XML files of the module packages in the NuGet cache; `search_docs` does not find them. I read the XML from the packages folder. ~5 min.

## Part RW2: profiles and follows

- Nothing missing: a join entity written by hand needs only the model and the store; the manifest `entities` entry and `ITenantScoped` are checked by the data layer with clear messages.

## Part RW3: articles, tags and the feed

- **No generator option for decision 9's update.** `entity add` always writes the native `PATCH` with `RequiresIfMatch()`/`CheckIfMatch`; an update without a precondition (`RetriesOnConflict()` and `ConflictRetry` in a new scope per attempt) had to be written by hand. An option such as `--update-retries` would have made the edit unnecessary. ~10 min.
- **Integer ids next to UUIDs.** RealWorld comment ids are integers. The module author guide's recipe "A number from a series" pointed to `IRequiresNumber` and `ISequenceAdmin`; the recipe says to "call `RequestNumber`", which is not a member of the interface (the entity sets `NumberSequenceKey` itself), and `NumberSequenceKey` must be ignored in the model by hand. ~10 min.

## Part RW4: comments and favorites

- **`--delete-permission` gates the operation and the button together.** The brief wants the operation gated by `Delete` (members delete their own) and the admin's Remove gated by `Moderate`. The generated `removePermission` constant and its comment anticipate exactly this, so the edit was one line; an option (`--remove-button-permission`) would have made it none. ~3 min.

## Part RW5: the native surface and the admin screens

- **The conformance suite's concurrency tests assume `If-Match` on the fixture collection's PATCH.** The only collection with a native create here is `Article`, whose update has no precondition by decision 9. I dropped the `concurrency` capability from the fixtures (documented in NOTES). Neither the fixtures schema nor the template says how to describe a resource whose update retries instead. ~10 min.
- **The conformance helper is the application's to write.** AGENTS.md describes it (a development-only command like `--mint-token` that calls `TenantProvisioner.EnsureAsync`), but the template has none; I wrote `--conformance-fixtures` in the host (tenant B, the accounts of both tenants as moderators, the tokens of every principal). A generated helper would have saved the work. ~15 min.
- **The web template's sign-in assumes `POST /api/v1/login` with `{email, password}` answering `{token}`.** This application's login is RealWorld's (`POST /api/users/login`, `{user: {...}}`). I rewrote `login` in `web/src/session.ts` and its generated tests. An option for the request and answer shape (or a documented adapter hook) would have avoided editing generated tests. ~10 min.
- **The generated screens of the first entity cannot drop the create form.** (See RW1.) The Account create form, its "+ Create" entry and two generated tests were removed by hand after `eolent web sync` made the client refuse `POST /api/v1/accounts`. ~10 min.
- **`eolent web sync` and the kit install need the tarballs in place first**; `web/README.md` and the template's `build/check-web-template.sh` (not in the application) were the only hints. The root AGENTS.md section "Until the Eolent packages are published" said it clearly once found. ~5 min.

## Part RW6 and RW7: the public site

- **`createPasswordSession` cannot keep the token where RealWorld wants it.** It stores a JSON record in `sessionStorage` under its own key; RealWorld needs the raw JWT in `localStorage["jwtToken"]` and four auth states. `storage` and `storageKey` options exist but not the format. I implemented `AuthSession` myself (the kit README says that is allowed). ~10 min.
- **`createClientFor` reports a network failure as the browser's `TypeError`, and a 200 whose body is not JSON as an `ApiError` with status 200.** Both are reasonable but undocumented in the README; the site's "Unable to connect" and "unavailable" handling depends on them, which I learned from `dist/client.js`. ~5 min.
- **No Markdown renderer in the kit, and no guidance on rendering user text safely.** I wrote a small renderer that builds React elements; a kit component would have helped. ~15 min.

## Part RW8: the stack in Compose

- **The template's Compose stack has one public service chosen by a profile (`api` or `web`).** An application with a public site and an admin needs both; I rewrote `compose.yaml` (site on 80/443, admin on its own port), dropped the `TENANT_*` variables (empty values override `appsettings.json` and break the fixed tenant), and changed `restore.sh`, which stops a service named `caddy`. ~15 min.
- **`migrate` runs the host's whole start-up**, so it needs every secret the start-up checks (here the moderator password too); the template's comment says so for the signing key only. ~3 min.
- **No licence list is produced by the template** (AGENTS.md says so). I wrote `site/scripts/third-party.mjs` and `scripts/third-party-dotnet.py`; one NuGet package (`MessageFormat`) states no licence in its metadata. ~10 min.
