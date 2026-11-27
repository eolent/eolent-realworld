RW7 is done: all 12 Playwright files pass (140 tests) and all 13 Hurl files pass.

The RW6 stage had already built every page of this half, because its own e2e files used them. On the first run of the six new files, 56 of 59 tests passed. The three failures came from two causes:

1. **`null-fields` (2 tests):** when a bio was null, the profile page left out its `<p>`, but the suite and the template expect an empty `.user-info p`. It now always renders the paragraph.
2. **`comments` › "should require login to post comment":** a signed-out visitor on an article page saw two links to `/login`, the navbar's and the one in the "Sign in to add comments" hint. The suite's check needs exactly one.
   - **Fix:** the hint's links are now `/login?redirect=/article/<slug>` and the register equivalent, and the sign-in and sign-up pages go back to the article after success.
   - **Safety check:** `redirect` only accepts a path on this site (`authSearch` in `site/src/router.tsx`), so it can't send anyone to another site.
   - **Unchanged:** the protected pages still send visitors to the plain `/login`.

**Other checks:**
- **.NET:** `dotnet build` passes with warnings as errors. The tests pass (6 architecture, 74 module, 61 host), and so does `--manifests=check`.
- **`site/`:** typecheck, build and 60 vitest tests pass. 7 of them are new, in `site/src/pages.test.tsx`, and cover what the e2e files don't reach. These include no e-mail address on a profile, only your own comment's delete, and the redirect check refusing other sites.
- **`web/`:** I didn't change it. This copy had no `node_modules`, so I ran `npm ci`; then its typecheck and 26 tests passed.

`NOTES.md` and `FINDINGS.md` have new RW7 sections. Both the site and the application are stopped again.

**Left:**
- The site is still not in `deploy/`.
- Moderators reading an account's e-mail is not yet recorded in the audit log.
- Deletes that cascade don't get an audit entry per row.

**The three most expensive findings:** this stage cost almost nothing on the Eolent side, because the work was all site code. Across the project, the three that cost the most are:
1. **RW6-1:** Eolent has no generator for a frontend outside its own kit, so every page of the site was written by hand.
2. **RW6-2 (~10 min):** there is no CORS setting, and no guide says where `UseCors` belongs in the pipeline.
3. **RW6-5 (~10 min):** the kit's sign-in session has no "can't tell yet" state, and its client always sends the token as `Bearer`.
