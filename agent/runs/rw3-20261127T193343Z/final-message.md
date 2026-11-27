RW3 is finished: all the stage's suites pass and the constraints hold.

**Oracle:** all 9 files pass (116 requests). That covers this stage's `articles`, `errors_articles`, `feed`, `pagination` and `tags`, and the four earlier files. The build has no warnings. `dotnet test` passes: architecture 6, module 58, host 43. `--manifests=check` passes. `dev/up.sh` and `dev/down.sh` each run twice in a row without error.

**What was built**
- **Article:** made with `eolent entity add`. I then added by hand a slug (the title in lower case with hyphens, plus 8 characters of the id; it never changes), the author's id, and a native `DELETE`.
- **ArticleTag:** a join table I wrote by hand, with no native endpoint. Tags keep the order they were sent.
- **`ArticleService` holds every rule**, so both surfaces obey them:
  - the author is the caller;
  - only the author can update an article (a moderator can't either);
  - deleting another person's article needs `Moderate`, and only through the native `DELETE`.
- **RealWorld surface:** create, get, update and delete; the list with `tag`, `author` and `favorited` filters, paged with `offset`, `limit` (default 20) and `articlesCount`; the feed; the tags; and the two favorite endpoints, which require sign-in. The native list stays keyset-paged.
- **Updates without a version:** `PUT` runs through `ConflictRetry`, and the native `PATCH` is declared `.RetriesOnConflict()`. When the retries run out, the surface answers `503 {"errors":{"server":["is busy, try again"]}}` with `Retry-After: 2`.
- **My own tests** check that:
  - no e-mail address appears in any article, author, list, feed or tag list, on either surface;
  - a member gets 403 on another member's article through either surface, and the database is unchanged;
  - a moderator's native `DELETE` succeeds, and the surface `DELETE` is refused;
  - 8 concurrent `PUT`s (3 rounds) and 8 concurrent native `PATCH`es all succeed, and each result is one writer's body and tags together.

**Deviations (in `NOTES.md`)**
- **The native `PATCH` has no `If-Match`.** The kernel says `.RetriesOnConflict()` can't be combined with `RequiresIfMatch`, so I followed the brief and made it last-write-wins. The native `DELETE` still requires `If-Match`.
- **A moderator can delete another's article only through the native `DELETE`.** The brief says moderators delete "through the native Delete operation", so a moderator gets 403 on `DELETE /api/articles/{slug}` for someone else's article.
- **I replaced the generated validators with hand-written rules,** so the surface can reliably answer "can't be blank".

**Left:** favorites come next stage. For now `favorited` is false, `favoritesCount` is 0, the `favorited` filter matches nothing, and the favorite endpoints return the article unchanged when it exists. Comments, the web project and the audited moderator read of e-mail addresses (carried over from RW1) are also still open.

**The three most expensive findings (in `FINDINGS.md`)**
1. **No native delete, reference field or unique field from the generator (~15 min).** `eolent entity add` makes no native `DELETE` and can't express the author reference or the unique slug, so I wrote all of these by hand.
2. **Text lengths (~8 min).** The MCP `add_entity` tool sends `length` as `len=N`, which the command line rejects, so no length works through the tool. The command line also refuses lengths above 4000, and its error message doesn't say there is a limit.
3. **The update contract (~6 min).** The generated `PATCH` requires `If-Match`, which the kernel says can't be combined with `.RetriesOnConflict()`, and the generator has no option for a last-write-wins update.
