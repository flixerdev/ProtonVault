# Universal Game Catalog Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans or superpowers:subagent-driven-development to implement task-by-task.

**Goal:** Recognize Steam games independently of preset availability.
**Architecture:** Pure Highball normalization, bounded cached provider, read-only API. Client integration is a separate phase.
**Tech Stack:** TypeScript, Fastify, Node 22, node:test.
**Spec:** docs/superpowers/specs/2026-12-29-universal-game-catalog.md

## Global constraints
CC0 curated only; exact AppID; no executable fixes; no runner changes; preserve existing auth and health-only behavior; no deployment. API baseline 31d9698, 8/8 tests passed. Preserve dirty macOS worktree.

## Review focus
Wrong AppID, ODbL prediction, blocked title, unknown renderer, upstream outage.

### Task 1 — Pure normalization (ProtonVault-API)
Files: src/gameCatalog.ts, test/gameCatalog.test.cjs.
Interface: normalizeHighball(appid: string, input: unknown): GameProfile | null.
GameProfile: appid, title, source='highball', status, sourceUrl, provenance, rendererHint (supported renderer or null), recipeAvailable boolean.
- [ ] Write tests asserting curated matching record accepted; mismatched nested or outer AppID, prediction, non-CC0, invalid schema rejected; blocked and unknown renderer yield null hint; malformed fields rejected.
- [ ] Run npm test; confirm new tests fail.
- [ ] Implement normalization; reuse validateConfiguration for renderer allowlist, never parse notes into commands. Construct source URL from validated slug or fixed provider AppID endpoint.
- [ ] Run npm test; zero failures. Commit only task files.

### Task 2 — Bounded provider
Files: src/highballProvider.ts, test/highballProvider.test.cjs.
Interface: lookup(appid: string): Promise<GameProfile | null>; injected fetch for tests.
- [ ] Test fixed HTTPS origin, numeric AppID validation, no redirects, 4s timeout, 256 KiB streaming response cap, 10-minute bounded cache (max 512 entries), 404 and upstream failure distinction, concurrent request coalescing.
- [ ] Run npm test; confirm failure.
- [ ] Implement provider with no user-controlled URL and no arbitrary executable content.
- [ ] Run npm test; zero failures. Commit task files.

### Task 3 — Read-only endpoint
Files: src/index.ts, test/gameCatalogRoute.test.cjs.
Interface: GET /catalog/games/:appid; returns {appid, recognition:'steam-appid', profile: GameProfile|null}; unknown compatibility is not incompatibility. Provider outage returns 503, invalid AppID 400. Gate with explicit CATALOG_ENABLED=true inside existing enabled production configuration; preserve health-only default.
- [ ] Write HTTP injection tests for valid, unknown, malformed, outage and disabled cases; no real network.
- [ ] Run npm test; confirm failure.
- [ ] Wire provider with injectable dependency and existing rate limiter.
- [ ] Run npm test; zero failures; inspect git diff. Commit task files.

## Subsequent separate phases
Native UI and local Steam identification; curated fix IDs and manual instructions; similarity matching only with verified technical metadata; dependency execution only after prefix safety and rollback design. Do not claim all catalog entries are applicable presets.
