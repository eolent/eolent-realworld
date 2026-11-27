# Stage RW7: the public site, second half

You start from the application of the stages before (a copy is your working folder; read its `NOTES.md` and `FINDINGS.md` first and keep adding to both). Everything of the earlier stages must keep passing: `oracle` (the 13 Hurl files) and `e2e` with the six files of the first half.

**Build the rest of the site**: the article page (body, tags, author, the actions for the author and for others), the editor (create and edit, tags), the profile page (the author's articles and favorites, follow and unfollow), settings (update the user, sign out), the comments (list, add, delete your own), favorite and unfavorite, follow and unfollow, `window.__conduit_debug__` as the selectors contract names it, null and empty fields rendered as the specification says, and text from the API never inserted as HTML (an article body is rendered as the specification says, safely).

`dev/site-up.sh` takes the API address from `SITE_API_URL`, as in the stage before.

**Suites that decide**: the Playwright files `articles`, `comments`, `social`, `settings`, `null-fields`, `xss-security` of the pinned commit, run by `e2e`. After this stage **all 12 Playwright files and all 13 Hurl files pass**; if a file of the first half now fails, fix it. A file that needs a page of the other half is yours to make pass here.

**Keep true**: the checks and the constraints of the earlier stages; tests of your own where the e2e files do not reach; an e-mail address of another account never on any page.
