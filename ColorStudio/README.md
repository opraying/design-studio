# ColorStudio

Browser color studio. `index.html` is the DOM and Tailwind class contract; `studio.mbt` is the JS bridge (`compute_studio_json`, `compile_tailwind_css_json`, and the preset/inspect exports) that feeds it through `opraying/tailwind`.

`StudioApp` (`cmd/Web/` and `cmd/Macos/`) is the ui-native app. Showcase and scale views still mirror this markup, so this tree stays as the web reference. It is not part of `./scripts/ci.sh`.

```bash
./ColorStudio/build.sh
# then open ColorStudio/index.html
node ColorStudio/verify-classes.mjs
```

`studio.mjs` is generated and gitignored. The chrome `DesignSystemSpec` name stays `color-system-studio`.
