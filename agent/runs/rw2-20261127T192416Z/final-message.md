RW2 is done: the `profiles` and `errors_profiles` suites pass, and `auth` and `errors_auth` still pass.

**Oracle:** a final run started from a stopped application ran all 4 files, 56 requests, 0 failures. `dotnet build` (warnings as errors), `dotnet test` (architecture 6, module 32, host 34) and `--manifests=check` all pass. `dev/up.sh` and `dev/down.sh` each work when run twice in a row.

**What was built**
- **`Follow` join entity:** written by hand, with no native endpoint. It allows one row per follower and followed account, and the database itself refuses a follow of oneself. Added through the `Follows` migration.
- **`ProfileService`** (in the module's Application project) holds every rule, so a later native API can call it:
  - Reading a profile needs no token. With a token, `following` says whether that caller follows the account.
  - Follow and unfollow need a signed-in caller.
  - An unknown username gets 404 `profile: not found`.
  - Following yourself gets 422 `profile: is invalid`.
  - Following twice, or unfollowing someone you don't follow, simply returns the resulting state.
  - A profile never carries an e-mail address.
- **The `/api/profiles/...` endpoints:** the read is public on purpose; follow and unfollow use `RequireAuthenticatedCaller()`. Like `PUT /api/user`, follow and unfollow run through `ConflictRetry`, the kernel's helper that repeats a request that lost a race.
- **My own tests** cover all of the above, plus concurrent follows and unfollows of the same pair. I also added a guard test: every endpoint under `/api/` (but not `/api/v1/`) must answer an anonymous request with 401, except three listed public ones. A new endpoint that forgets authentication fails it.

**One deviation (in `NOTES.md`):** `Follow` has a version column although a follow is never changed. Without it, two simultaneous unfollows of the same pair gave the loser a 500 instead of a retry; my concurrency test caught this. I dropped and recreated the local development database once, because it had a migration that I later deleted.

**What is left:** the audited read of e-mail addresses (carried over from RW1), then articles, comments, tags, favorites, the feed and the site.

**The three most expensive findings (in `FINDINGS.md`):**
1. **A lost race on a delete is not retried (~15 min).** Eolent's unit of work reports it as a raw Entity Framework error unless the entity is versioned, so `ConflictRetry` doesn't retry it and the caller gets a 500. `ConflictRetry`'s own documentation says a concurrent delete counts as a conflict.
2. **No generator for a join entity (~10 min).** `add_entity` has no reference fields, no unique pair and no "no endpoints" option, so `Follow` was written by hand in every layer.
3. **No `migrations remove` (~8 min).** Deleting a migration's files leaves the model snapshot stale. I rebuilt the snapshot by hand from the Initial migration and reset the development database.
