# Local Models Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement task-by-task. Execute directly in this session, with one fresh review at the end.

**Goal:** Implement the approved optional loaded-model monitoring and controls for Ollama/oMLX.
**Architecture:** Pure normalized models and provider decoders; isolated HTTP/Keychain boundaries; a MainActor store owns polling, preferences and actions; reusable SwiftUI models/settings views plug into the mounted popover.
**Tech stack:** SwiftUI/AppKit, URLSession, Security; macOS 14+, no packages.
**Spec:** `docs/superpowers/specs/2026-11-23-local-models-design.md`.

## Constraints

- Monitoring, controls and menu speed default off; no live requests/actions in previews or tests.
- No invented unavailable metrics, credential logging, prompt capture, redirects, or process killing.
- Preserve existing layouts/history, typography, content sizing and preferences.
- Figma, PR/merge and release remain outside this implementation task.

## Review focus

- Configuration changes during a request cannot publish old data or execute an action against another endpoint.
- Disabled/stale/unsupported providers cannot stop or unload; accepted unload stays pending until confirmed.
- Hidden/no-opt-in states do not poll; repeated refresh/action requests do not overlap indefinitely.
- Names with spaces/slashes/Unicode remain valid model identities and are encoded into one path segment.
- Missing/negative/malformed metrics and partial request rates never become fabricated zero/live aggregates.

### 1. Provider models and HTTP boundary

Files: new `meters/LocalModelData.swift`, `meters/LocalModelClient.swift`, `tests/LocalModelTests.swift`.

- [x] Write failing fixtures for both provider payloads, estimates, missing data, capability flags, malformed payloads, dates and identity collisions.
- [x] Implement normalized `LoadedModel`, `ModelRequest`, provider identities, typed decoder and sanitized failures.
- [x] Test URL validation/encoding, Bearer headers, status handling, cancellation and exact action requests with an isolated transport. Implement ephemeral URLSession transport with redirects refused.
- [x] Run provider/HTTP tests green.

### 2. Preferences, credentials and polling store

Files: new `meters/LocalModelCredentials.swift`, `meters/LocalModelsStore.swift`, `tests/LocalModelsStoreTests.swift`.

- [x] Write failing tests for defaults, disabled/hidden polling, stale errors, late responses after reconfigure, invalid control requests, pending unload and fresh confirmation, menu rate coverage.
- [x] Implement Keychain credential storage behind an injectable protocol; no production key access in tests.
- [x] Implement store polling lifecycle, error/stale states, actionable capability checks and configuration generation guards. Test with actor-backed fixtures, never live servers.

### 3. Native views and integration

Files: new `meters/LocalModelsView.swift`, `meters/ModelConnectionSettingsView.swift`; modify `StatsView.swift`, `AppearanceSettingsView.swift`, `MetersApp.swift`, `MenuBarRenderer.swift`, `UIPreviews.swift`.

- [x] Add model rows, disclosures, source/status labels, request details and confirmations; keep history mounted.
- [x] Add independent settings toggles and inline connection form with secure key entry/replacement/removal and immediate refresh.
- [x] Wire visibility, preference reload and optional explicitly labeled oMLX menu speed. Add renderer tests for unavailable/nonfinite rates.
- [x] Add isolated sample previews, including offline/auth/empty/estimated/control states. Update documentation capture compile inputs for new view dependencies.

### 4. Verification and documentation

- [x] Run all standalone suites plus Debug/Release builds and whitespace checks.
- [x] Inspect native layouts/settings in light/dark, short height caps and expanded states with fixture data; verify no network or Keychain side effects in previews.
- [x] Fresh read-only review of the complete change, address important findings with regression tests.
- [x] Update README/roadmap for implemented capabilities and limitations. Leave ready for review without publishing or changing Figma.

## Outcome — 2026-11-23

Implemented on `codex/local-model-monitoring`, retaining the existing checkout. Six standalone suites pass. Debug and Release builds pass with signing disabled. Native fixture renders cover both appearances, expanded details, connections, preferences, empty/auth/offline states and a capped full dashboard. README rendered through GitHub Markdown, opened locally in the browser, visually inspected; all images loaded and dark picture sources selected correctly.

Fresh read-only review found two edge cases, both addressed: missing monitoring endpoint guidance (GET 404 regression) and accepted controls remaining pending after disconnection (timeout regression observed RED→GREEN). Explicit credential removal also works for disabled providers. An earlier overlapping-poll regression was observed RED→GREEN. Previews use one isolated defaults suite per scenario and fixture clients/vaults.

Limits: current upstream schemas were checked, but installed Ollama/oMLX version compatibility and real Keychain permission behavior still need a local smoke test. No real model-control requests were sent. No Figma edits, PR, merge or release were made; working changes remain available for review.

### UI follow-up — menu styles and discoverability

Addressed user-reported plain-text oMLX speed in Symbols/Micro meters. Symbols now use a model-stack icon, shared with the larger empty-model state. Micro meters use a matching 4×12 vertical track scaled to the recent observed oMLX peak, with neutral color and explicit tooltip/docs; an initial tiny sparkline was replaced after user feedback about its fragmented appearance. The renderer regression failed on the old plain-text implementation and on the sparkline dimensions, then passed after each fix. Store tests cover fresh sample history, missing-sample gaps and clearing history on connection changes. History is bounded to 30 samples.

Configure connections is a full-width bordered button with a network icon and accessibility hint. Recovery actions are bordered too. Added light/dark menu-style Canvas previews and documentation captures. Updated the approved README hero illustration's connection-button treatment; no Figma synchronization or model-server actions.

### Documentation refresh

Refreshed standard and model native captures after the final UI follow-ups, retaining the approved README hero illustration. Added oMLX Main API key screenshots (both appearances), a connection/setup guide, and all three speed-style images directly in the README. Gallery covers both providers’ connection forms and clarifies the model-stack empty state and recent-peak micro-meter scale. Browser checks: all 13 README images and all 34 gallery images loaded; no gallery horizontal overflow; README dark picture sources selected correctly. Native API-key form and browser layouts visually inspected. Debug build passed for the configurable initial provider used in captures. Figma remains unchanged.
