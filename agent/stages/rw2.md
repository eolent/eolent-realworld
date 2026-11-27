# Stage RW2: profiles and follows

You start from the application of the stages before (a copy of it is your working folder; read its `NOTES.md` and `FINDINGS.md` first and keep adding to both). Add profiles and follows.

**Build**: `GET /api/profiles/{username}` (public; with a token it reports whether the caller follows), `POST` and `DELETE /api/profiles/{username}/follow` (authenticated), a join entity for the follow relation (unique pair, written by you; no native endpoint, decision 8 of the brief), the application service behind them (so a later native surface can call it), and the errors of the profile endpoints in the RealWorld shape.

**Suites that decide**: `profiles`, `errors_profiles`. The earlier suites (`auth`, `errors_auth`) must stay green: `oracle` with no names runs all of them.

**Keep true**: no e-mail in a profile; no new endpoint outside the security pipeline; tests of your own for what the brief's rules require of this stage (a follow of oneself or of an unknown account, an anonymous profile read, `following` per caller).
