# Roadmap

Current development and planned work, without committed release dates.

## Local models — implemented in source, awaiting release

- [x] Optional Ollama and oMLX loaded-model section in all three panel layouts.
- [x] Reported model allocation, estimates, provider labels and expandable details.
- [x] Configurable server addresses and API keys stored in macOS Keychain.
- [x] oMLX request phases, input/output token counts and reported live generation speed, where available.
- [x] Optional oMLX speed in the menu bar; reduced polling when hidden and paused when unused.
- [x] Optional, confirmed unload actions; per-request oMLX stop when the engine advertises support.
- [x] Freshness checks, stale rows and connection/authentication failures without fabricated metrics.
- [x] Sample-based native previews, decoder/client/store regression tests and light/dark documentation images.

The server APIs vary by installed version. The implementation is verified against documented/current upstream payloads with isolated fixtures; compatibility with the user's running versions and Keychain permissions still needs a local smoke test. No real model-control requests were issued during development.

Ollama's `/api/ps` supplies loaded-model details, not passive live token counters or request cancellation. oMLX's `/admin/api/activity` exposes request metrics; current upstream reports recent decode speed through `tokens_per_second`. Admin endpoints generally require the main key. Memory overlaps system RAM and is not additive.

References: [Ollama running models](https://docs.ollama.com/api/ps), [Ollama usage](https://docs.ollama.com/api/usage), [oMLX admin API](https://github.com/jundot/omlx/blob/main/docs/admin-api.md), [oMLX activity implementation](https://github.com/jundot/omlx/blob/main/omlx/admin/routes.py).

## Next for local models

- [ ] Validate and document a supported installed-version compatibility matrix.
- [ ] Consider opt-in session totals without collecting prompt/response content or secrets.
- [ ] Evaluate an explicit Ollama instrumentation hook or local proxy for live token tracking across clients.
- [ ] Preserve exact final-response prompt/output totals; never count streaming chunks as tokens.

## Other planned improvements

- [ ] Network and disk activity.
- [ ] Choose which metrics appear in the menu bar.
- [ ] Custom refresh interval.
