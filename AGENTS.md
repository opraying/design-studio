# example-design-studio

Standalone example under `mbt-examples/` (`opraying/design-studio`, `native+js`). It is the Design System Studio app and depends on `opraying/ui`, `ui-kit`, `ui-native`, `tailwind`, and `colors`. `StudioCore` and `StudioApp` stay free of platform FFI. Build and release independently of `boom/holt` and `verx/studio`.

## Layout

| Path | Role |
| --- | --- |
| `StudioCore/` | OKLCH and contrast solver, scales, presets, exporters (`native+js`) |
| `StudioApp/` | Application shell (`native+js`) |
| `cmd/Web/` | Browser DOM runner |
| `cmd/Macos/` | AppKit runner, including `--smoke` |
| `ColorStudio/` | Web color studio (DOM + Tailwind class contract). Reference for the ui-native app; not a CI target |
| `mx.toml` | Unified `mx` (`opraying/xtool`) app manifest (macOS / Web entries, capabilities, signing) |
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
| R2 | App check / pack / run / dev | `mx check` / `mx pack -t macos-arm64` / `mx run -t macos-arm64` / `mx dev` | manual `.app` / `Info.plist` assembly |
| R3 | Web bundle | `./scripts/build-web.sh` | committing `cmd/Web/studio-web.js` |
| R4 | Full CI gate (**once** at end) | `./scripts/ci.sh` | skipping either target |

## Guardrails

- **Write-if-changed**: Keep `moon fmt` idempotent.
- **Regression check**: After editing scripts or this file, run `../../mbt-platforms/verify-script-ux.sh` and `../../mbt-platforms/bench-platforms.py --help`.

## Workspace & Temporary Files

- **Shared workspace**: Attach via `mbt-workspace ws init --extra-member <this-repo>` and `source "$HOME/.cache/mbt/workspaces/core/env.sh"` (one shared `_build/` + `ccache`). Never commit in-repo `_build/`, `.mooncakes/`, or `moon.work`, and keep registry pins only in `moon.mod`.
- **Temp files (`scratchpad/`)**: Put all agent temp files, logs, screenshots, and probes in `scratchpad/` (gitignored & `.moonignore`d) — never `/tmp`, `$TMPDIR`, or `$HOME`. Never commit or import it.

## Development & Release Workflow

- **Daily loop**: Load workspace env → iterate across this app and upstream `opraying/*` packages → run `mx dev` / `mx run -t macos-arm64 -- --smoke` / `mx pack -t macos-universal` → commit.
- **Releases**: Example app (not published to the MoonBit registry). Never manually bump upstream `opraying/*` versions during dev; `mbt-workspace milestone consumers` validates this app against each new milestone in an isolated `MOON_WORK=off` worktree (`mbt-workspace/RELEASE_FLOW.md`).
