RW8 is finished: `deploy/check.sh` passes, and all 13 Hurl files pass against the Compose stack and against the `dev/up.sh` host. The earlier stages' checks still pass.

**Oracle results**
- **Against the stack:** `deploy/check.sh` ran `HOST=http://127.0.0.1:18080 oracle --running` through Caddy against the Production host. 13 of 13 files and 157 requests passed.
- **Both at once:** I ran it again while `dev/up.sh` was running, then ran `oracle --running` against the development host. Both were 13 of 13.
- **Plain `oracle`:** 13 of 13.
- **Other checks:** `dotnet build` (warnings as errors), `dotnet test` (6 + 74 + 61) and `--manifests=check` pass, and so do the site's typecheck and its 60 tests.
- **A forced failure** (`CHECK_START_TIMEOUT=1`) exits 1 and leaves no containers, volumes or `deploy/.check/` behind.

**What was built**
- **The stack** (`deploy/compose.yaml`): PostgreSQL, the template's `migrate` service, the host in Production, and one Caddy image from the new `deploy/public/`.
  - That image builds both the site and the admin. The site is on `SITE_ADDRESS` and the admin on `ADMIN_ADDRESS` (`:8081` by default).
  - Both addresses pass `/api` and `/openapi` to the host, so the site calls its own origin and needs no CORS. `/health` is not reachable from outside.
- **Secrets:** compose refuses to start when the database password, the signing key, or the moderator's e-mail or password is missing, and `check.sh` confirms this. `.env.example` has no usable values. I scanned the folder and no secret is in a file.
- **`deploy/check.sh`:**
  - It uses its own project name, with throwaway secrets from `openssl` and ports 18080, 18081 and 18443 on 127.0.0.1.
  - It runs `config`, starts the stack from scratch, probes it, then runs the Hurl suite.
  - It always ends with `down -v`. The built images are kept as a cache.
  - Without the harness it falls back to `hurl` with `HURL_DIR`.
- **`README.md`** is rewritten. `DEPLOYMENT.md`, `AGENTS.md` and `.env.example` are adapted to this application. `NOTICE` is new, and the built site ships a copy as `NOTICE.txt` next to the stylesheet and the avatar.

**Deviations, all in `NOTES.md`**
- **Eolent packages:** they are not on nuget.org, so the host image gets them from a folder of package files passed in at build time. It defaults to `deploy/nuget-feed/` (set `NUGET_FEED` to change it), and `check.sh` fills it from the local NuGet cache. I did this instead of committing a `nuget.config`, which would break every developer's restore when the folder is missing.
- **Admin on its own address:** the admin is on a second address rather than a path such as `/admin/`, because a path would need changes in the kit's shell and router.

**What's left**
- The template's backup and restore scripts were not run against this stack.
- The admin on its own port is plain http unless `ADMIN_ADDRESS` is a domain.
- **Copyright line:** the inputs don't include RealWorld's `LICENSE` file. `NOTICE` names "the RealWorld project authors" instead of quoting the exact copyright line; someone should check it against the original.
- Still open from earlier stages: moderators' reads of e-mail addresses are not audited, and rows removed by a database cascade get no audit entry of their own.

**The three most expensive findings this stage (`FINDINGS.md` RW8)**
1. The template's `DEPLOYMENT.md` and `.env.example` assume the identity module and an outside identity provider, so I rewrote them by hand (about 15 min).
2. The template's `deploy/` has room for only one frontend, with no guidance on serving a second (about 15 min).
3. The template's only way to get unpublished Eolent packages into the image is a `.nuget-feed` folder plus a committed `nuget.config`, and nothing creates the folder (about 10 min).

A smaller one: the template's Caddy health check never turned healthy here because `wget localhost` goes to `::1`, which made `up --wait` fail.
