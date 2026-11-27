RW4 is finished: all 13 Hurl files pass (157 requests), and the constraints hold.

**Results**
- **Oracle:** the four files of this stage (`comments`, `errors_comments`, `errors_authorization`, `favorites`) passed on the first run, and the full run with no names passed twice.
- **Checks:** the build has no warnings, `dotnet test` passes (architecture 6, module 74, host 50), and `--manifests=check` passes. The host tests need `dev/up.sh` running first, because the oracle shuts PostgreSQL down when it stops the app.

**What was built**
- **`Comment`**, made with `eolent entity add` and then edited by hand:
  - It has an article, an author and a body.
  - The Hurl files require integer comment ids, but Eolent ids are UUIDs. So each comment also gets a `Number` that the database draws from a sequence. The RealWorld surface shows it as `id`; the native API keeps the UUID and shows both.
  - Native API: list, get, create, and DELETE with If-Match.
- **Ownership and moderation for comments** live in `CommentService`, so both surfaces obey them. Members can delete only their own comments. A moderator can delete another person's comment only through the native DELETE; on `/api/*` they get 403, the same reading I used for articles in RW3.
- **`Favorite`** is a join table written by hand, with one row per article and account. `favorited`, `favoritesCount` and the `?favorited=` filter are database queries, not stored counters.
- **Concurrent favorites** of the same article by the same account all return 200 and leave one row; the use case is retried when the second insert hits the unique index. Concurrent unfavorites behave the same way.
- **Deleting an article** removes its comments and favorites through cascading foreign keys in the database.
- **Error names on comment paths:** an unknown slug answers `article: not found` and an unknown comment `comment: not found`. An endpoint can now say which resource it is working on, because the path alone can't tell.
- **Host tests** cover each "keep true" rule:
  - a member can't delete another's comment through either surface;
  - a moderator's native DELETE of another's comment succeeds, and is refused on the surface;
  - no e-mail address appears in comments or their authors on either surface;
  - deleting an article takes its comments and favorites;
  - concurrent favorites leave one row with no error.

**Deviations (in `NOTES.md`)**
- I removed the PATCH and the `Conduit.Comments.Update` permission that the generator added, because the brief's permission table has no comment update.

**What's left**
- The audited read of e-mail addresses by moderators, still open since RW1.
- Comments and favorites removed by an article's cascade probably get no audit entry of their own; I couldn't confirm either way from the Eolent docs.
- The web project.

**The three most expensive findings**
1. **No way to generate an integer number beside the UUID** (~10 min). I wrote a sequence with PostgreSQL-specific SQL by hand in a module layer that is otherwise database-neutral.
2. **`entity add` always generates an update operation and permission** (~6 min). There's no option to leave them out, and a manifest that still names a removed permission won't load until you edit it by hand.
3. **Two smaller gaps** (~4 min each):
   - The docs don't say whether rows removed by a database cascade are audited.
   - A unique-index violation on a join table still doesn't count as a lost race for `ConflictRetry` (this application now has three such tables).
