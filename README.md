# example-design-studio

Standalone example (`opraying/design-studio`) under `mbt-examples/`. Cross-platform **Design System Studio** built cleanly on `opraying/ui`, `opraying/ui-kit`, `opraying/ui-native`, `opraying/tailwind`, and `opraying/colors` (`native + js`, single codebase running on macOS AppKit & Web DOM).

## Architecture

- **`StudioCore/`** (`native+js`, zero FFI): Pure OKLCH + WCAG/APCA contrast solver, Naive HSL vs OKLCH step-500 perceptual comparison, 6-hue 50–900 accessible scales, semantic token audit table, 5 Signature Styles + 4 HOLT Families + classic Studio presets, and MoonBit / CSS / JSON code exporters.
- **`StudioApp/`** (`native+js`, zero FFI): Pure `@Ui` + `@UiNative` + `@UiKit` application shell with scoped `DesignSystemSpec` preview isolation (`@UiNative.theme_scope("preview", ...)`).
- **`cmd/Web/`** (`js`): Browser DOM runner via `@UiNativeDom.mount`.
- **`cmd/Macos/`** (`native`): Native macOS AppKit runner via `@UiAppKit.mount_window` (zero JS engine), with `--smoke` verification mode.
- **`ColorStudio/`**: Browser color studio kept as the web markup and Tailwind class reference. Rebuild with `./ColorStudio/build.sh`. Not part of CI.

## Commands

Cross-platform building, packaging, live dev auto-restart, and pre-flight auditing are handled by **`mx`** (`opraying/xtool`) using [`mx.toml`](mx.toml):

```bash
# Pre-flight manifest & artifact check
mx check

# Live watch + auto-restart on macOS
mx dev -t macos-arm64

# Build, pack (.app / .dmg / .pkg / macos-universal), and run
mx pack -t macos-arm64 --release
mx pack -t macos-universal -f dmg --release
mx run -t macos-arm64 -- --smoke

# Repo CI gate (native + js check/test)
./scripts/ci.sh
```

Commands and invariants are in [`AGENTS.md`](AGENTS.md).

## Changelog

See [`CHANGELOG.md`](CHANGELOG.md).

## License

Apache-2.0 (see [LICENSE](LICENSE)).
