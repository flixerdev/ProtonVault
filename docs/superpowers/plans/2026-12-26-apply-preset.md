# Apply Preset Implementation Plan
> **For agentic workers:** Execute task-by-task and verify before release.
**Goal:** Apply per-game runner and launch options with explicit confirmation.
**Architecture:** Preserve compatibility-only API; add full restore preparation and reuse transactional backups and rollback.
**Tech Stack:** Swift, SwiftUI, VDF.
- Add fixture tests for both fields, unrelated games and stale preview.
- Add full restore API, validate installed runner and Steam closed, verify both writes.
- Wire preview and actions; retain manual copy while Steam runs.
- Run tests and package locally; no publication.
