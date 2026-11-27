# Stage RW1: accounts and tokens

You start in an empty folder: create the application there (`RealWorld`, API only: no web project yet) and the module `Conduit`.

**Build**: the entity `Account` (username, e-mail, bio, image as generated fields; the hash and the moderator flag are yours to add), registration, login, the current user, update user, issue and reading of the token (`Token` and `Bearer`), the error branch of the surface, the `IGrantStore`, the moderator bootstrap and `set-moderator` (decisions 3, 4, 5, 7 of the brief), `dev/up.sh` and `dev/down.sh`.

**Suites that decide** (Hurl files of the pinned commit): `auth`, `errors_auth`. All other Hurl files may fail; they belong to later stages.

**Tests of your own, at least** (the rules of the brief that the Hurl files do not reach):
- the Production host refuses to start for each bad signing key and each bad bootstrap password, and starts with good ones;
- no secret (hash, password, key, bootstrap password) in any log line, outbox row, audit entry or event;
- the OpenAPI description names neither the hash nor the flag; the native account list (moderator) has the e-mail and neither of them;
- a member's native account list and get are 403; no `/api/*` response of the stage contains another person's e-mail;
- `PUT /api/user` with `isModerator: true` leaves it false; a member's `set-moderator` is 403; a moderator may promote and demote; two concurrent demotions of the only two moderators end with one moderator;
- the bootstrap creates one moderator once, and two concurrent starts end with one moderator and both succeed;
- an undeclared endpoint under `/api/` (not `/api/v1/`) is not reported by the kernel's check, and one under `/api/v1/` is (the scope the surface relies on);
- the audit log records the creation of an account with the hash redacted (the audit and the manifest check must work for the namespace `RealWorld.Conduit.*`).
