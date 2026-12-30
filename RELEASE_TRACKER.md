# ProtonVault 2.1.0 · December 30, 2026

**NO-GO pending production bookmark verification and owner approval.** Build 8 supersedes build 7 (8640df4). The local draft records the exact candidate SHA. Original checkouts preserved. API test clone 1b4d398 extends 4b77910 with integration coverage only.

- P0 owner report. Build 7 adds bookmarks but removal shows a generic error. The same catch handled POST and GET failures. Build 8 identifies rejected writes by HTTP status and updates the icon, count and Saved after a successful write even if refresh fails.
- Isolated MariaDB 11.4.14, socket only. With DELETE withheld, POST /community/activity enabled=false returned 500 at DELETE FROM pv_community_activity (1142 ER_TABLEACCESS_DENIED_ERROR). Granting DELETE on that fixture table passed scripts/activity-integration.cjs for both providers, repeated removal, two accounts and API restart. Production cause remains unknown.
- Owner action. Correlate a failed removal with the deployed API revision, POST status and subsequent GET status. For a 500 inspect server errors and runtime grants read-only. If 1142 is confirmed, obtain approval for a narrowly scoped grant. Retest removal, reload and restart before GO. Keep credentials and user data out of evidence.
- GUI fixture verified rejected removal, successful removal with failed refresh, empty Saved and outline icon with zero count after session restoration. Owner confirmed improved MacGamingDB loading and GTA V Enhanced artwork on build 7.

- P0 fixed. Original build-app.sh stamped 2.0.0 build 6 and omitted the SwiftPM bundle. bash native/check-package.sh reproduced fatalError in the generated accessor on an isolated app copy. Copying the bundle before signing and correcting metadata passed both PNG checks.
- P0 verified in isolation. The packaged app launched with a disposable home, network blocked and fixture Steam data. SwiftUI tests used simulated account and catalog responses. Verified sign-in, session restoration, offline recovery, sign-out, report import and bookmarks. Steam was running, so Apply correctly refused. Tested the underlying restore transaction and rollback on fixtures, including an unrelated game setting. Live OpenID and full offline Apply remain untested.
- P1. Production health and two Discover pages returned 200, anonymous activity and saved returned 401. Separate /catalog/games/769 returned 404. OnlineCatalogSection has no caller in this candidate. Fixed Saved count and game search by including external bookmarks. Reset filters now preserves the active tab. Verified two catalog pages, retry after failure, report reopening, and CrossOver and Parallels badges.
- P2. Checked navigation, branding and layout at 910 × 600 in the harness and 1130 × 735 in the packaged app.

## Verification

- The isolated XCTest run used the native sources and tests plus the GUI harness. 100 native tests and one GUI test passed, zero failures, six skipped (live catalog, Steam read, store, prefix, RDR2 and real runner switch).
- python3 -m unittest discover -s tests passed 10. API npm test passed 29 including upstream failure, cache and access checks. Additional node --test ../isolation.test.cjs passed three cases including two-account isolation and repeated imports/views.
- From native run bash build-app.sh, bash check-package.sh and bash build-dmg.sh. Image verification, mounted copy comparison, ARM64, version 2.1.0 build 8 and codesign --verify --deep --strict passed. Ad-hoc signed. Rebuilds can differ in timestamps.
- ../build8/build/ProtonVault-2.1.0-arm64.dmg and matching .sha256 passed shasum -a 256 -c. Digest 6e27e5f4914601d005afa0461b28269b7f3fe1f56e6d759566a8768affcbae98.

## Handoff

Next, after approval, make the verified commit available on GitHub and create the unpublished draft using ../build8/github-draft.json. GitHub rejected the earlier local-only target with HTTP 422. Attach only the DMG and checksum from ../build8/build. Verify the draft SHA, asset digests and visibility. Run the final smoke and obtain approval before publication. Keep the existing API deployment in place.

Rollback by quitting ProtonVault and restoring the previous app copy or verified v2.0.0 DMG. Preserve local presets. For an applied preset, quit Steam and restore only the matching account and game backup after reviewing changes. No API migration was performed. Recover source in a separate clone from ../build8/checkpoint.bundle.
