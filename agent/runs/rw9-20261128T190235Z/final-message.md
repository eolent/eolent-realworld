The whole application is built, and every suite the stage names passes. Nothing is stuck.

**Results**
- **Hurl (`oracle`, no names):** all 13 files pass (157 requests), against `dev/up.sh` and also against the Compose stack.
- **Playwright (`e2e`, all 12 files):** 140 passed, none failed.
- **Conformance (`dev/conformance.sh`):** 45 pass, 0 fail, 4 skipped. The 4 need a host principal that may switch tenants, and this app has no host operators.
- **`deploy/check.sh`:** green. It builds the stack with throwaway secrets on ports 18080/18081, runs the 13 Hurl files, then removes the containers, volumes and env file.
- **.NET:** the build has 0 warnings (warnings are errors) and `--manifests=check` is clean. Unit 14/14, architecture 6/6, integration 22/22. The integration tests cover each rule of decisions 4–7, the concurrent demotion and bootstrap races, and ownership on both surfaces.
- **Site:** typecheck, 15 tests and build pass. **Admin web project:** typecheck, 32 tests (including the remove-button and Account-screen permission tests) and build pass.

**Deviations** (each is explained in `NOTES.md`)
- **Slugs:** they always end with a piece of the article's id. Two parallel creations of the same title otherwise collided, and Eolent can't retry a commit in the same request.
- **`.RetriesOnConflict()`:** it sits on the surface's `PUT`, not the native `PATCH`. The kernel won't allow it next to `RequiresIfMatch`, and the conformance suite needs the If-Match behaviour. When the retries run out, the surface answers `503 {"errors":{"server":["unavailable"]}}` with `Retry-After`.
- **`set-moderator` body:** it is `{"moderator": bool}`, so the OpenAPI description never names the flag.
- **Moderators can also read the audit log** (`Audit.AuditLogs.Read`).
- **Comment ids:** the surface uses a per-tenant integer from the kernel's sequence; the native record keeps its UUID.

**What's left**
- No host principal for those 4 conformance tests.
- `MessageFormat` 8.0.0, which the Eolent kernel depends on, declares no licence in its package. `THIRD-PARTY.md` says so.
- Promotions and demotions take up to 30 s to show, because the kernel caches permissions that long.
- The integration tests need `dev/up.sh` running.

**Three most expensive findings** (all 23 are in `FINDINGS.md`)
1. **Conformance setup (~35 min):** nothing generates the second tenant and its principals, so I wrote a development-only `--conformance-setup` command. The host's 10 s tenant-directory cache then broke the first run. I could only find the audit permission names by reading the embedded manifests out of the DLLs.
2. **Serializable check-and-change (~25 min):** the "count moderators, then demote" step in one serializable transaction failed at runtime, because the retrying execution strategy forbids user transactions. Nothing documents how a use case should do this.
3. **Reusing a failed unit of work (~25 min):** after a unique-index failure the unit of work refuses a second commit, which forced the slug redesign.

Nothing is committed; the harness does that. `PROVENANCE.md` and `agent/`, which the README links to, are expected from the harness and don't exist in the folder yet.
