# ProtonVault 2.1.0 · December 30, 2026

**NO-GO for publication pending approval and final smoke.** The verified candidate is the commit containing this tracker on release/2.1.0-candidate. The local draft records its full SHA. Main beta/unified-navigation e8b8cdb had 23 changed or new files, preserved in the candidate clone. Native feature/native-game-catalog 214f494 clean. API feature/universal-game-catalog 4b77910 with untracked .DS_Store. GitHub main e8b8cdb, beta 1aa6436. Installed 2.1.0 build 7 rc.1.

- P0 fixed. Original build-app.sh stamped 2.0.0 build 6 and omitted the SwiftPM bundle. bash native/check-package.sh reproduced fatalError in the generated accessor on an isolated app copy. Copying the bundle before signing and correcting metadata passed both PNG checks.
- P0 verified in isolation. The packaged app launched with a disposable home, network blocked and fixture Steam data. SwiftUI tests used simulated account and catalog responses. Verified sign-in, session restoration, offline recovery, sign-out, report import and bookmarks. Steam was running, so Apply correctly refused. Tested the underlying restore transaction and rollback on fixtures, including an unrelated game setting. Live OpenID and full offline Apply remain untested.
- P1. Production health and two Discover pages returned 200, anonymous activity and saved returned 401. Separate /catalog/games/769 returned 404. OnlineCatalogSection has no caller in this candidate. Fixed Saved count and game search by including external bookmarks. Reset filters now preserves the active tab. Verified two catalog pages, retry after failure, report reopening, and CrossOver and Parallels badges.
- P2. Checked navigation, branding and layout at 910 × 600 in the harness and 1130 × 735 in the packaged app.

## Verification

- The isolated XCTest run used the native sources and tests plus the GUI harness. 99 native tests and one GUI test passed, zero failures, six skipped (live catalog, Steam read, store, prefix, RDR2 and real runner switch).
- python3 -m unittest discover -s tests passed 10. API npm test passed 29 including upstream failure, cache and access checks. Additional node --test ../isolation.test.cjs passed three cases including two-account isolation and repeated imports/views.
- From native run bash build-app.sh, bash check-package.sh and bash build-dmg.sh. Image verification, mounted copy comparison, ARM64, version 2.1.0 build 7 and codesign --verify --deep --strict passed. Ad-hoc signed. Rebuilds can differ in timestamps.
- ../final/build/ProtonVault-2.1.0-arm64.dmg and matching .sha256 passed shasum -a 256 -c. Digest e3a70d3b79f3d9626bc390fd51bc80b7c3eb94071ef44c1a42f91caf0f78acfa.

## Handoff

Next, after approval, make the verified commit available on GitHub and create the unpublished draft using ../final/github-draft.json. GitHub rejected the earlier local-only target with HTTP 422. Attach only the DMG and checksum from ../final/build. Verify the draft SHA, asset digests and visibility. Run the final smoke and obtain approval before publication. Keep the existing API deployment in place.

Rollback by quitting ProtonVault and restoring the previous app copy or verified v2.0.0 DMG. Preserve local presets. For an applied preset, quit Steam and restore only the matching account and game backup after reviewing changes. No API migration was performed. Recover source in a separate clone from ../final/checkpoint.bundle.
