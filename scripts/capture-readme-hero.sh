#!/bin/bash
# Static, approved design illustration; no model servers, credentials or app preferences.
set -euo pipefail
task_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$task_root"
task_session="$(agent-browser session id --scope worktree --prefix meters-hero)"
trap 'agent-browser --session "$task_session" close >/dev/null 2>&1 || true' EXIT
agent-browser --session "$task_session" open "file://$task_root/scripts/readme-hero.html"
agent-browser --session "$task_session" set viewport 1400 1040 2
agent-browser --session "$task_session" wait --fn 'Array.from(document.images).every(i => i.complete && i.naturalWidth > 0)'
agent-browser --session "$task_session" screenshot "$task_root/docs/images/hero.png"
