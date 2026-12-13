#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
local_moon_home="${repo_root}/../../mbt-platforms/local-registry/moon-home"
if [[ -z "${MOON_HOME:-}" && -d "${local_moon_home}" ]]; then
  export MOON_HOME="${local_moon_home}"
fi
unset MOON_REGISTRY_API MOONCAKES_REGISTRY
export MOON_WORK=off

echo "==> 1. Format check (scripts/check-fmt.sh)"
./scripts/check-fmt.sh

echo "==> 2. Interfaces (moon info StudioCore StudioApp)"
moon info StudioCore StudioApp

echo "==> 3. Native tests (StudioCore StudioApp)"
moon test --target native StudioCore StudioApp

echo "==> 4. JS tests (StudioCore StudioApp)"
moon test --target js StudioCore StudioApp

echo "==> 5. Web DOM bundle (scripts/build-web.sh)"
./scripts/build-web.sh

if [[ "$(uname -s)" == "Darwin" ]]; then
  echo "==> 6. macOS native binary build (moon build --target native cmd/Macos)"
  moon build --target native cmd/Macos
fi

echo "CI passed!"
