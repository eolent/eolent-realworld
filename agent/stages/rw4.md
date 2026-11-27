# Stage RW4: comments and favorites

You start from the application of the stages before (a copy is your working folder; read its `NOTES.md` and `FINDINGS.md` first and keep adding to both).

**Build**: the entity `Comment` (use `add_entity`/`eolent entity add`; its native endpoints, its permissions including `Delete` and `Moderate` from the brief's table, ownership in the application service) and `Favorite` (a join entity written by you, no native endpoint). On the RealWorld surface: list, create and delete the comments of an article (the list is public, with a token each comment's author reports `following`), favorite and unfavorite an article for a signed-in caller. The article bodies and lists of the earlier stage now carry the real `favorited` and `favoritesCount` (counts from queries, not stored counters), and the `favorited` filter of the article list matches. The favorite endpoints of the earlier stage, which only answered for a signed-in caller, now do their work.

**Suites that decide**: `comments`, `errors_comments`, `errors_authorization`, `favorites`. The earlier suites must stay green: `oracle` with no names runs all of them (after this stage all 13 Hurl files of the pinned commit pass; if one of them is not listed in this stage's files and fails, say so in `NOTES.md`).

**Keep true**: a member cannot delete another member's comment through either surface, and a moderator's native `DELETE` of another's comment succeeds; no e-mail address in a comment or its author; deleting an article takes its comments and favorites with it; tests of your own for each, and for a concurrent favorite of the same article by the same account (one row, no error).
