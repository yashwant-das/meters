# Local models in Meters

Approved interactive concept: `.superpowers/model-monitor-mock/index.html`. User approved implementation on 2026-11-23.

## Product behavior

- Optional Loaded models section beneath the Activity overview and before history; available in all three layouts without replacing existing monitoring.
- Rows show model name, provider, reported allocation (mark estimates ≈), and current activity only when known. Expand for provider-supported details.
- Ollama: `/api/ps` loaded size, GPU allocation, context capacity, expiry; no invented live token speed or busy/idle state. Unload through empty `/api/generate` with `keep_alive: 0`.
- oMLX: `/admin/api/activity` loaded models, actual/estimated size, waiting/prefilling/generating requests, counts and reported speed. Per-request Stop appears only with `request_abort` capability; unload is distinct.
- Confirm model-control actions. Explain that oMLX unload can interrupt active work; Ollama unload may wait on active work. Keep rows while unload is pending until a fresh poll confirms absence. Do not claim an exact amount of reclaimed RAM.
- Offline/auth/error states preserve last-known rows with a clear stale label and disabled controls. Unknown data remains unavailable, not zero. Empty connected providers show a genuine empty state.
- Customize independently controls the section, providers, control actions, and optional live oMLX speed in the menu bar. Monitoring/controls/speed start off; providers default on behind the opt-in.
- Connection settings use configurable HTTP(S) server addresses, oMLX main API key and optional Ollama proxy key, stored in macOS Keychain. No key in UserDefaults, logs, error text, screenshots, or fixtures. Empty key entry preserves an existing key; removing it is explicit.
- No requests while monitoring is disabled. Poll every 2s when visible; pause when hidden unless menu speed is enabled, then use 5s active / 15s idle intervals. Cancel or discard obsolete results after configuration changes.
- Keep the native adaptive palette, 316-point panel, dynamic height, scrolling middle, fixed header/footer, and existing history. Never attribute whole-machine CPU/GPU percentages to individual models.

## Scope and implementation decisions

Use URLSession with ephemeral state, bounded timeouts, HTTP status validation, no automatic redirects or credential forwarding, and typed decoders tolerant of optional fields. Distinct provider+model identities prevent collisions. Capability checks govern actions; unsupported endpoint/engine responses are actionable errors.

Prefer actual oMLX allocation; use its estimate only when actual size is absent. Optional menu speed is explicitly labeled oMLX and withheld when activity is stale/incomplete. It is not a combined speed across Ollama and oMLX.

No inference proxy, prompt/response collection, model download/delete, process killing, actual stop/unload against the user's servers, release, merge, or Figma synchronization in this implementation task.

## Sources checked

- https://docs.ollama.com/api/ps
- https://docs.ollama.com/api/usage
- https://github.com/ollama/ollama/blob/main/docs/api.md
- https://github.com/jundot/omlx/blob/main/docs/admin-api.md
- https://github.com/jundot/omlx/blob/main/omlx/admin/routes.py (`request_abort`, actual/estimated allocation, live request rows)

Installed versions may expose fewer capabilities. UI and controls must degrade accordingly.
