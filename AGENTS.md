# design-studio

`opraying/design-studio` (`native+js`) is the Design System Studio app. It depends on `opraying/ui`, `ui-kit`, `ui-native`, `tailwind`, and `colors`. `StudioCore` and `StudioApp` stay free of platform FFI.

## Layout

| Path | Role |
| --- | --- |
| `StudioCore/` | OKLCH and contrast solver, scales, presets, exporters (`native+js`) |
| `StudioApp/` | Application shell (`native+js`) |
| `cmd/Web/` | Browser DOM runner |
| `cmd/Macos/` | AppKit runner, including `--smoke` |
| `ColorStudio/` | Web color studio (DOM + Tailwind class contract). Reference for the ui-native app; not a CI target |
| `scripts/` | `ci.sh`, `check-fmt.sh`, `build-web.sh` |
| `README.md`, `CHANGELOG.md` | Introduction and release notes |

## Invariants

- **Core stays portable**: `StudioCore` and `StudioApp` must pass `native` and `js` with no platform FFI.
- **Runners stay thin**: `cmd/Web/` and `cmd/Macos/` mount the same app. Do not fork studio logic into a runner.
- **ColorStudio stays the web reference**: `ColorStudio` is the browser HTML contract. Do not port product behavior back into it, and do not add it to `ci.sh`.
- **Generated bundle is not source**: `cmd/Web/studio-web.js` comes from `./scripts/build-web.sh`. `ColorStudio/studio.mjs` comes from `ColorStudio/build.sh`. Both are gitignored.
- **Single-process checking & loop bans**: Run `./scripts/ci.sh` once. Do not loop `moon check` per package and do not delete `_build` first.
- **No machine-local paths or credentials**: Resolve `MOON_HOME` from the environment. Do not commit a user-specific path.

## Forced Recipes

| # | Situation | Command (from repo root) | Forbidden substitutes |
| --- | --- | --- | --- |
| R1 | Formatting | `./scripts/check-fmt.sh` | `moon fmt --check` across `.mooncakes` |
| R2 | Web bundle | `./scripts/build-web.sh` | committing `cmd/Web/studio-web.js` |
| R3 | Full CI gate (**once** at end) | `./scripts/ci.sh` | skipping either target |

## Guardrails

- **Write-if-changed**: Keep `moon fmt` idempotent.
- **Regression check**: After editing scripts or this file, run `../../mbt-platforms/verify-script-ux.sh` and `../../mbt-platforms/bench-platforms.py --help`.
