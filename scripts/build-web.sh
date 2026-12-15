#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
shared_env="${HOME}/.cache/mbt/workspaces/core/env.sh"

if [[ -f "${shared_env}" ]]; then
  # shellcheck disable=SC1090
  source "${shared_env}"
else
  local_moon_home="${repo_root}/../../mbt-platforms/local-registry/moon-home"
  if [[ -z "${MOON_HOME:-}" && -d "${local_moon_home}" ]]; then
    export MOON_HOME="${local_moon_home}"
  fi
  unset MOON_REGISTRY_API MOONCAKES_REGISTRY
  export MOON_WORK=off
fi

moon build --release --target js cmd/Web
out_js="${HOLT_MOON_TARGET:-_build}/js/release/build/opraying/design-studio/cmd/Web/Web.js"
if [[ ! -f "${out_js}" ]]; then
  out_js="_build/js/release/build/cmd/Web/Web.js"
fi
cp "${out_js}" cmd/Web/studio-web.js
echo "Built cmd/Web/studio-web.js ($(wc -c < cmd/Web/studio-web.js) bytes)"
