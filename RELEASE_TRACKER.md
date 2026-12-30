# ProtonVault 2.1.0 · December 30, 2026

**NO-GO pending isolated GUI smoke and approval.** Candidate 441b244 on release/2.1.0-candidate. Main beta/unified-navigation e8b8cdb had 23 changed or new files, preserved in the candidate clone. Native feature/native-game-catalog 214f494 clean. API feature/universal-game-catalog 4b77910 with untracked .DS_Store. GitHub main e8b8cdb, beta 1aa6436. Installed 2.1.0 build 7 rc.1.

- P0 fixed. Original build-app.sh stamped 2.0.0 build 6 and omitted the SwiftPM bundle. bash native/check-package.sh reproduced fatalError in the generated accessor on an isolated app copy. Copying the bundle before signing and correcting metadata passed both PNG checks.
- P0 pending. Validate launch, session restore, sign-out and preset workflow with disposable accounts and fixture Steam data. The API tests use injected storage. No live writes.
- P1. Production health and two Discover pages returned 200, anonymous activity and saved returned 401. Separate /catalog/games/769 returned 404. OnlineCatalogSection has no caller in this candidate. Check visible reports, bookmarks and offline retry in the GUI.
- P2 pending. Check navigation, branding and layout at minimum and default sizes.

## Verification

- cd native and run swift test. 98 passed, zero failures, six skipped (live catalog, Steam read, store, prefix, RDR2 and real runner switch).
- python3 -m unittest discover -s tests passed 10. API npm test passed 29 including upstream failure, cache and access checks. Additional node --test ../isolation.test.cjs passed three cases including two-account isolation and repeated imports/views.
- From native run bash build-app.sh, bash check-package.sh and bash build-dmg.sh. Image verification, mounted copy comparison, ARM64, version 2.1.0 build 7 and codesign --verify --deep --strict passed. Ad-hoc signed. Rebuilds can differ in timestamps.
- ../build/ProtonVault-2.1.0-arm64.dmg and matching .sha256 passed shasum -a 256 -c. Digest 22d1e643cd98945dc56c7afe203d41bc128f5ccb2da4155b2630486f60f44573.

## Handoff

Next launch ../install/ProtonVault.app in a disposable macOS profile with fixture Steam data and a test API. Verify the workflows above. GitHub draft text is RELEASE_NOTES.md. Target v2.1.0 at the verified candidate commit once available remotely. Attach both files from ../build. Hold publication and deployment for approval.

Rollback by quitting ProtonVault and restoring the previous app copy or verified v2.0.0 DMG. Preserve local presets. For an applied preset, quit Steam and restore only the matching account and game backup after reviewing changes. No API migration was performed. Recover source in a separate clone from ../checkpoint.bundle.
