RW6 is finished: all of the stage's suites pass and the constraints hold.

**Results**
- **e2e** (all six files of the stage, run the way the harness runs them): **81 passed, 0 failed.**
- **oracle**: all 13 Hurl files pass (157 requests).
- **Conformance suite**: 42 pass, 0 fail, 4 skipped, the same as RW5.
- **.NET**: the build passes with warnings as errors. Tests: architecture 6, module 74, host 61. `--manifests=check` passes.
- **`web/`**: typecheck, 26 tests and build pass.
- **`site/`**: typecheck, 53 vitest tests and build pass.

**What's new**
- **`site/`**:
  - Built with Vite, React 19, TanStack Router and Query, the shared stylesheet and the default avatar. It uses `@eolent/core` for the session and `@eolent/api-client` (`createClientFor`, typed from the pinned `openapi.yml`), with `parseError` reading the `{"errors": …}` bodies.
  - The token is in `localStorage["jwtToken"]`. `window.__conduit_debug__` is there for the suite.
  - If the user can't be fetched at start, the site goes into an "unavailable" mode: it keeps the token and shows "Connecting…".
  - Article bodies are turned into React elements by a small Markdown renderer, so text from the API never becomes HTML.
- **Host**: `SiteCors.cs` allows the site's origin (`http://localhost:3000`) in Development only. Host tests check that Production sends no CORS header and that a 401 still carries it in Development.
- **Scripts**:
  - `dev/site-up.sh` builds for `SITE_API_URL` and serves on port 3000. Running it twice leaves things up, and the served copy is kept apart from any build by hand.
  - `dev/site-down.sh` stops the site.
  - `dev/seed.sh` makes the `johndoe` fixtures through the API and can be run again safely.
- **Licence list**: `site/THIRD-PARTY.md` lists the two new packages, `@tanstack/react-router` and `@tanstack/react-query` (MIT).

**Decisions to know about**
- **I built the whole site, not half of it.** The stage's own `navigation` and `error-handling` files use the editor, settings, article page, comments, follow and favorites, so placeholders would have failed them. These pages have not been run against the next stage's own e2e files yet.
- **`dev/seed.sh` may reset `johndoe`.** The development database already had a `johndoe` with an unknown password. In that case the seed signs in as the bootstrap moderator and resets johndoe's e-mail and password through the native `PATCH /api/v1/accounts/{id}`. That is still the API, not the database, and it is written in `NOTES.md`.

**Left to do**
- The next stage's e2e files.
- The site is not in `deploy/` yet.
- Still open from earlier stages: the audited read of e-mail by moderators, and audit entries for comments and favorites deleted along with an article.

**The three most expensive findings** (in `FINDINGS.md`)
1. **No generator for a frontend outside the admin kit (~25 min).** `eolent web add` and `web sync` only make the admin project and only read the host's own API description. The site, and the script that types it from the pinned YAML file, were written by hand.
2. **No CORS guidance (~10 min).** Nothing in Eolent says how to allow a browser on another origin, or where `UseCors` goes relative to the problem details, authentication and the RealWorld error branch.
3. **The kit's sign-in contract can't say "unavailable" (~10 min).** It only knows signed in or not, so the site keeps its own state alongside it. Its user has no image, and the client always sends `Bearer` from a single token source. Sending the stored token as `Token` on the start-up check relies on an undocumented detail of how the client merges headers.
