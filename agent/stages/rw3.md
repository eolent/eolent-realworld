# Stage RW3: articles, tags and the feed

You start from the application of the stages before (a copy is your working folder; read its `NOTES.md` and `FINDINGS.md` first and keep adding to both).

**Build**: the entities `Article` (use `add_entity`/`eolent entity add` for it, with the fields that may appear in its generated records; its native endpoints, permissions and the `Delete` and `Moderate` permissions of the brief's table are part of the stage) and `ArticleTag` (written by you, no native endpoint); on the RealWorld surface: create, get, update and delete of an article, the list with the filters `tag`, `author`, `favorited` and the paging `offset` and `limit` (default 20, `articlesCount`) **next to** the native keyset list, the feed of the accounts the caller follows, and the list of tags. The rules of decisions 6, 8 and 9 of the brief apply (slugs, tag order, no `body` in a list item, ownership in the application service so the native `PATCH` and `DELETE` obey it too, `PUT` through `ConflictRetry` with `.RetriesOnConflict()` on the native update; say in `NOTES.md` how the surface maps the 503 of an exhausted retry).

**Favorites come in the next stage.** The article bodies already carry `favorited` and `favoritesCount`: answer `false` and `0` for now. `errors_articles.hurl` calls the favorite and unfavorite endpoints without a token: map `POST` and `DELETE /api/articles/{slug}/favorite` as authenticated endpoints (they answer 401 as the file asserts); what they do for a signed-in caller is the next stage's.

**Suites that decide**: `articles`, `errors_articles`, `feed`, `pagination`, `tags`. The earlier suites must stay green: `oracle` with no names runs all of them.

**Keep true**: no e-mail address in an article, an author or a tag list; a member cannot change or delete another member's article through either surface, and a moderator's native `DELETE` of another's article succeeds; tests of your own for each (the brief's table and the concurrent `PUT` that must not fail).
