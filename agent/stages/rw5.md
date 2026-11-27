# Stage RW5: the native surface and the admin screens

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
