///|
/// Pure `@Ui` + `@UiNative` + `@UiKit` model, state transitions, and scoped
/// `DesignSystemSpec` synchronization for Design System Studio v3.

///|
#derive(Eq, Debug)
pub(all) enum StudioTab {
  Scales
  Gallery
  Showcase
}

///|
pub(all) struct SavedThemeEntry {
  id : String
  name : String
  config : @StudioCore.StudioConfig
}

///|
pub(all) struct StudioModel {
  config : @StudioCore.StudioConfig
  snapshot : @StudioCore.StudioSnapshot
  active_preset_id : String
  active_tab : StudioTab
  open_sections : Map[String, Bool]
  saved_themes : Array[SavedThemeEntry]
  dirty : Bool
  // Scales interactive state
  chart_hidden_hues : Map[String, Bool]
  selected_swatch : (String, @StudioCore.SwatchInfo)?
  matrix_mode : String
  selected_matrix_cell : (Int32, Int32)
  token_filter : String
  export_format : String
  import_json_text : String
  // Gallery interactive state
  gallery_input : String
  gallery_email : String
  gallery_region : String
  gallery_region_open : Bool
  gallery_checked_wcag : Bool
  gallery_checked_dark : Bool
  gallery_checked_corners : Bool
  gallery_radio : String
  gallery_switch_motion : Bool
  gallery_switch_autosave : Bool
  gallery_slider : Double
  gallery_toggle : String
  gallery_accordion_open : String
  gallery_dialog_open : Bool
  gallery_demo_tab : String
  gallery_page : Int32
  gallery_dismissed_alerts : Map[String, Bool]
  gallery_table_filter : String
  gallery_selected_invoices : Map[String, Bool]
  // Showcase interactive state
  showcase_screen : String
  showcase_window_active : Bool
  showcase_active_thread : String
  showcase_tool_open : Bool
  showcase_approval : String
  showcase_composer : String
  showcase_sent_messages : Array[String]
  showcase_dash_nav : String
  showcase_invite_email : String
  toast_title : String
  toast_text : String
  /// Bumped by `JumpToExport`: the workspace scrolls to the end (Section 7) each
  /// time it changes. `0` = never requested.
  export_jump : Int32
  studio_dark : Bool
  /// Spring the Motion sliders edit (Web `ui.spring`).
  active_spring : String
  /// Saved theme being renamed inline: `(id, draft name)`.
  renaming : (String, String)?
  /// Window width in points (drives chart scale, like the Web SVG viewBox fit).
  viewport_w : Double
  /// Wall time of the last `compute_snapshot` (0 when the host gave no clock).
  compute_ms : Double
  /// Live `TailwindSheet` over the mounted class lists: rule count, CSS bytes
  /// and compile time. `sheet_rules == 0` = not measured yet.
  sheet_rules : Int32
  sheet_bytes : Int32
  sheet_ms : Double
  preview_env_ref : @UiKitAuthoring.KitEnvRef
  chrome_env_ref : @UiKitAuthoring.KitEnvRef
  dialog_open_sig : @Reactive.Signal[Bool]
  dispatch_ref : Ref[(StudioMsg) -> Unit]
  skin_rev : Ref[Int32]
}

///|
pub(all) enum StudioMsg {
  SelectPreset(String)
  SaveTheme
  SaveThemeCopy
  LoadSavedTheme(String)
  DeleteSavedTheme(String)
  ResetDefaults
  SetPreviewDark(Bool)
  ToggleStudioDark
  ToggleWcagSolver
  SetContrastTarget(String)
  SetSurfaceContrast(Double)
  SetThemeName(String)
  SetSeedHex(String, String)
  PinPaletteSlot(String, String)
  UnpinPaletteSlot(String)
  UnpinAllSlots
  SetSpacingUnit(Double)
  SetRadiusStyle(String)
  SetRadiusScale(Double)
  SetCornerCurve(String)
  SetBorderWidth(Double)
  SetShadowStrength(Double)
  SetSurfaceStyle(String)
  SetTexture(String)
  SetFontSans(String)
  SetFontMono(String)
  SetTypeScale(Double)
  SetTypeLeading(Double)
  SetDuration(String, Double)
  SetSpringPreset(String)
  SetSpringParam(Int32, Double)
  StartRename(String)
  EditRename(String)
  CommitRename
  CancelRename
  ViewportResized(Double)
  SetSheetStats(Int32, Int32, Double)
  OpenSpringLab
  SetCvdMode(String)
  SetCvdSeverity(Double)
  SetTab(StudioTab)
  JumpToExport
  ToggleSection(String)
  CopyText(String, String)
  CopyExport(String)
  DownloadExport(String)
  ClipboardDone(String, String)
  ClearToast
  // Scales
  ToggleChartHue(String)
  InspectSwatch(String, @StudioCore.SwatchInfo)
  ClearSwatchInspector
  SetMatrixMode(String)
  SelectMatrixCell(Int32, Int32)
  SetTokenFilter(String)
  SetExportFormat(String)
  SetImportJson(String)
  ImportThemeJson
  // Gallery
  GallerySetInput(String)
  GallerySetEmail(String)
  GalleryToggleRegion
  GallerySetRegion(String)
  GalleryToggleWcag
  GalleryToggleDark
  GalleryToggleCorners
  GallerySetRadio(String)
  GalleryToggleMotion
  GalleryToggleAutosave
  GallerySetSlider(Double)
  GallerySetToggle(String)
  GalleryToggleAccordion(String)
  GallerySetDialogOpen(Bool)
  GallerySetDemoTab(String)
  GallerySetPage(Int32)
  GalleryDismissAlert(String)
  GalleryRestoreAlerts
  GallerySetTableFilter(String)
  GalleryToggleInvoice(String)
  GallerySimulateProgress
  GalleryShowToast(String, String)
  // Showcase
  ShowcaseSetScreen(String)
  ShowcaseToggleWindowActive
  ShowcaseSelectThread(String)
  ShowcaseToggleTool
  ShowcaseSetApproval(String)
  ShowcaseSetComposer(String)
  ShowcaseSendMessage
  ShowcaseSetDashNav(String)
  ShowcaseSetInviteEmail(String)
  ShowcaseSendInvite
}

///|
fn make_studio_skin(
  ds : @TailwindTokens.DesignSystemSpec,
  rev : Int32,
) -> @UiKitSkinCore.Skin {
  @UiKitSkinCore.Skin::new(
    "\{ds.name}#\{rev}",
    base=ds,
    palette=@UiKitSkinCore.palette_from_tokens(ds),
  )
}

///|
fn StudioModel::with_config(
  self : StudioModel,
  cfg : @StudioCore.StudioConfig,
  design_hub : @UiNative.DesignHub,
  preset_id~ : String = self.active_preset_id,
  dirty~ : Bool = true,
) -> StudioModel {
  let t0 = (studio_clock.val)()
  let snapshot = @StudioCore.compute_snapshot(cfg)
  let compute_ms = (studio_clock.val)() - t0
  design_hub.set_scoped_design_system(
    "preview",
    snapshot.design,
    dark=cfg.is_dark,
  )
  design_hub.set_scoped_design_system(
    "chrome",
    snapshot.chrome_design,
    dark=cfg.is_dark,
  )
  self.skin_rev.val += 1
  let rev = self.skin_rev.val
  match self.preview_env_ref.env() {
    Some(env) => {
      ignore(env.skin.set(make_studio_skin(snapshot.design, rev)))
      ignore(env.dark.set(cfg.is_dark))
    }
    None => ()
  }
  match self.chrome_env_ref.env() {
    Some(env) => {
      ignore(env.skin.set(make_studio_skin(snapshot.chrome_design, rev)))
      ignore(env.dark.set(cfg.is_dark))
    }
    None => ()
  }
  {
    ..self,
    config: cfg,
    snapshot,
    active_preset_id: preset_id,
    dirty,
    compute_ms,
  }
}

///|
/// Millisecond clock supplied by the host (`set_studio_clock`); the default
/// reports 0 so the package stays free of platform time APIs.
let studio_clock : Ref[() -> Double] = Ref(fn() { 0.0 })

///|
/// Install a monotonic millisecond clock used to time `compute_snapshot`.
pub fn set_studio_clock(now_ms : () -> Double) -> Unit {
  studio_clock.val = now_ms
}

///|
/// `scroll_into_view` target: the Gallery "Motion & Spring Lab" card (Web `#spring-lab`).
let spring_lab_ref : @Ui.ElemRef[Unit] = @Ui.elem_ref("spring-lab")

///|
/// Spring edited by the Motion sliders: the selected one when the config has it.
fn active_spring_name(m : StudioModel) -> String {
  if m.config.springs.contains(m.active_spring) {
    m.active_spring
  } else {
    "snappy"
  }
}

///|
fn export_payload(m : StudioModel, format : String) -> (String, String, String) {
  match format {
    "shadcn-css" =>
      (
        "shadcn OKLCH vars",
        "shadcn.css",
        m.snapshot.design.to_oklch_css_variables_stylesheet(),
      )
    "codex-css" =>
      (
        "Codex Desktop vars",
        "codex.css",
        m.snapshot.semantic_design.to_oklch_css_variables_stylesheet(),
      )
    "holt-json" =>
      (
        "HOLT DesignSystemSpec JSON",
        "holt.design-system.json",
        m.snapshot.to_holt_json_str(),
      )
    "mbt" => ("MoonBit code", "design_system.mbt", m.config.to_moonbit_code())
    "ds-json" =>
      (
        "DesignSystem JSON",
        "design-system.json",
        m.snapshot.design.to_json_str(),
      )
    "theme-mbt" =>
      (
        "MoonBit ThemeSeed",
        "theme.mbt",
        "// ThemeSeed for \{m.config.name}\n" + m.config.to_moonbit_code(),
      )
    "bundle-json" => ("Studio config", "studio.json", m.snapshot.to_json_str())
    "page-css" =>
      (
        "Compiled page CSS",
        "page.css",
        m.snapshot.chrome_design.to_oklch_css_variables_stylesheet() +
        "\n/* [data-ds-preview] */\n" +
        m.snapshot.to_css_variables(),
      )
    _ =>
      ("CSS Variables + @theme", "tailwind.css", m.snapshot.to_css_variables())
  }
}

///|
fn parse_target_name(raw : String) -> @TailwindTokens.ContrastTarget {
  match raw {
    "soft" => @TailwindTokens.ContrastTarget::Soft
    "aaa" => @TailwindTokens.ContrastTarget::High
    _ => @TailwindTokens.ContrastTarget::Standard
  }
}

///|
pub fn studio_app(
  hub : @UiNative.DeviceHub,
  design_hub? : @UiNative.DesignHub,
) -> @Ui.UiComp[Unit, StudioModel, StudioMsg, @Ui.NoEnv] {
  studio_app_with(hub, design_hub?)
}

///|
pub fn studio_app_with(
  hub : @UiNative.DeviceHub,
  design_hub? : @UiNative.DesignHub,
  preset_id~ : String = "material-tonal",
  tab~ : StudioTab = Scales,
  showcase_screen~ : String = "agent",
) -> @Ui.UiComp[Unit, StudioModel, StudioMsg, @Ui.NoEnv] {
  let dh = design_hub.unwrap_or_else(fn() { @UiNative.DesignHub::new() })
  let visited_scales = Ref(tab == Scales)
  let visited_gallery = Ref(tab == Gallery)
  let visited_showcase = Ref(tab == Showcase)
  let scales_slot : @Ui.BoundChildSlot[Unit, StudioModel, StudioMsg, @Ui.NoEnv] = scales_tab_comp.bind_child_opt(
    "tab-scales",
    props=fn(m, _p) {
      if visited_scales.val || m.active_tab == Scales {
        visited_scales.val = true
        Some({ model: m, })
      } else {
        None
      }
    },
    on_emit=forward_msg,
  )
  let gallery_slot : @Ui.BoundChildSlot[Unit, StudioModel, StudioMsg, @Ui.NoEnv] = gallery_tab_comp.bind_child_opt(
    "tab-gallery",
    props=fn(m, _p) {
      if visited_gallery.val || m.active_tab == Gallery {
        visited_gallery.val = true
        Some({ model: m, })
      } else {
        None
      }
    },
    on_emit=forward_msg,
  )
  let showcase_slot : @Ui.BoundChildSlot[
    Unit,
    StudioModel,
    StudioMsg,
    @Ui.NoEnv,
  ] = showcase_tab_comp.bind_child_opt(
    "tab-showcase",
    props=fn(m, _p) {
      if visited_showcase.val || m.active_tab == Showcase {
        visited_showcase.val = true
        Some({ model: m, })
      } else {
        None
      }
    },
    on_emit=forward_msg,
  )
  let dispatch_ref : Ref[(StudioMsg) -> Unit] = Ref(fn(_) { () })
  @Ui.UiComp::make(
    "DesignSystemStudio",
    shares=[
      @UiKitAuthoring.kit_env_share(fn(m : StudioModel) {
        Some(m.preview_env_ref)
      }),
    ],
    children=[scales_slot.decl(), gallery_slot.decl(), showcase_slot.decl()],
    init=fn(ctx) {
      let cfg = @StudioCore.find_preset_config(preset_id).unwrap_or_else(fn() {
        @StudioCore.default_config()
      })
      let t0 = (studio_clock.val)()
      let snapshot = @StudioCore.compute_snapshot(cfg)
      let compute_ms = (studio_clock.val)() - t0
      dh.set_design_system(snapshot.chrome_design)
      dh.set_scoped_design_system("preview", snapshot.design, dark=cfg.is_dark)
      dh.set_scoped_design_system(
        "chrome",
        snapshot.chrome_design,
        dark=cfg.is_dark,
      )
      let skin_rev : Ref[Int32] = Ref(1)
      let preview_env = @UiKitComponents.catalog_env(
        make_studio_skin(snapshot.design, skin_rev.val),
      )
      ignore(preview_env.dark.set(cfg.is_dark))
      let chrome_env = @UiKitComponents.catalog_env(
        make_studio_skin(snapshot.chrome_design, skin_rev.val),
      )
      ignore(chrome_env.dark.set(cfg.is_dark))
      let preview_env_ref = @UiKitAuthoring.KitEnvRef::new(preview_env)
      let chrome_env_ref = @UiKitAuthoring.KitEnvRef::new(chrome_env)
      let dialog_open_sig = @Reactive.Signal::new(false)
      let open_sections : Map[String, Bool] = Map([
        ("theme", true),
        ("appearance", true),
        ("presets", true),
        ("seeds", true),
        ("palette", false),
        ("shape", false),
        ("typography", false),
        ("motion", false),
        ("cvd", false),
      ])
      ctx.set({
        config: cfg,
        snapshot,
        active_preset_id: cfg.preset_id,
        active_tab: tab,
        open_sections,
        saved_themes: [],
        dirty: false,
        chart_hidden_hues: Map([]),
        selected_swatch: None,
        matrix_mode: "wcag",
        selected_matrix_cell: (8, 0),
        token_filter: "",
        export_format: "css",
        import_json_text: "",
        gallery_input: "herdr-moonbit-migration",
        gallery_email: "design@opraying",
        gallery_region: "us-east",
        gallery_region_open: false,
        gallery_checked_wcag: true,
        gallery_checked_dark: false,
        gallery_checked_corners: true,
        gallery_radio: "comfortable",
        gallery_switch_motion: false,
        gallery_switch_autosave: true,
        gallery_slider: 70.0,
        gallery_toggle: "aa",
        gallery_accordion_open: "tokens",
        gallery_dialog_open: false,
        gallery_demo_tab: "overview",
        gallery_page: 1,
        gallery_dismissed_alerts: Map([]),
        gallery_table_filter: "",
        gallery_selected_invoices: Map([("INV-2041", true), ("INV-2043", true)]),
        showcase_screen,
        showcase_window_active: true,
        showcase_active_thread: "migration",
        showcase_tool_open: true,
        showcase_approval: "pending",
        showcase_composer: "",
        showcase_sent_messages: [],
        showcase_dash_nav: "dashboard",
        showcase_invite_email: "design@opraying.dev",
        toast_title: "Clipboard",
        toast_text: "",
        export_jump: 0,
        studio_dark: false,
        active_spring: "snappy",
        renaming: None,
        viewport_w: hub.state().dimensions.width,
        compute_ms,
        sheet_rules: 0,
        sheet_bytes: 0,
        sheet_ms: 0.0,
        preview_env_ref,
        chrome_env_ref,
        dialog_open_sig,
        dispatch_ref,
        skin_rev,
      })
    },
    update=fn(ctx, msg) {
      let m = ctx.model()
      match msg {
        SelectPreset(id) =>
          match @StudioCore.find_preset_config(id) {
            Some(cfg) =>
              ctx.set({
                ..m.with_config(cfg, dh, preset_id=id, dirty=false),
                selected_swatch: None,
              })
            None => ctx.set(m)
          }
        SaveTheme => {
          let next = m.saved_themes.copy()
          let slug = @StudioCore.slugify(m.config.name)
          let mut replaced = false
          for i in 0..<next.length() {
            if next[i].id == slug {
              next[i] = { id: slug, name: m.config.name, config: m.config, }
              replaced = true
              break
            }
          }
          if !replaced {
            next.push({ id: slug, name: m.config.name, config: m.config, })
          }
          ctx.set({
            ..m,
            saved_themes: next,
            dirty: false,
            toast_title: "Library",
            toast_text: "Saved \"\{m.config.name}\" to library",
          })
        }
        SaveThemeCopy => {
          let copy_name = m.config.name + " Copy"
          let copy_cfg = { ..m.config, name: copy_name, }
          let id = @StudioCore.slugify(copy_name) +
            "-" +
            (m.saved_themes.length() + 1).to_string()
          let next = m.saved_themes.copy()
          next.push({ id, name: copy_name, config: copy_cfg, })
          ctx.set({
            ..m.with_config(copy_cfg, dh, dirty=false),
            saved_themes: next,
            toast_title: "Library",
            toast_text: "Saved copy \"\{copy_name}\"",
          })
        }
        LoadSavedTheme(id) => {
          let mut found : @StudioCore.StudioConfig? = None
          for e in m.saved_themes {
            if e.id == id {
              found = Some(e.config)
              break
            }
          }
          match found {
            Some(cfg) =>
              ctx.set(
                m.with_config(cfg, dh, preset_id=cfg.preset_id, dirty=false),
              )
            None => ctx.set(m)
          }
        }
        DeleteSavedTheme(id) => {
          let next = m.saved_themes.filter(fn(e) { e.id != id })
          ctx.set({ ..m, saved_themes: next, })
        }
        ResetDefaults => {
          let cfg = @StudioCore.default_config()
          ctx.set({
            ..m.with_config(cfg, dh, preset_id=cfg.preset_id, dirty=false),
            selected_swatch: None,
            chart_hidden_hues: Map([]),
            token_filter: "",
          })
        }
        SetPreviewDark(is_dark) =>
          ctx.set(m.with_config({ ..m.config, is_dark, }, dh))
        ToggleStudioDark => {
          let next_dark = !m.config.is_dark
          ctx.set({
            ..m.with_config({ ..m.config, is_dark: next_dark, }, dh),
            studio_dark: next_dark,
          })
        }
        ToggleWcagSolver =>
          ctx.set(
            m.with_config(
              { ..m.config, enforce_wcag: !m.config.enforce_wcag, },
              dh,
            ),
          )
        SetContrastTarget(raw) =>
          ctx.set(
            m.with_config({ ..m.config, target: parse_target_name(raw), }, dh),
          )
        SetSurfaceContrast(c) => {
          let clamped = c.max(0.0).min(100.0)
          ctx.set(m.with_config({ ..m.config, contrast: clamped, }, dh))
        }
        SetThemeName(name) => ctx.set(m.with_config({ ..m.config, name, }, dh))
        SetSeedHex(role, raw) => {
          let cfg = m.config
          let next_cfg = match role {
            "surface" =>
              if cfg.is_dark {
                {
                  ..cfg,
                  dark_surface: @StudioCore.parse_hex_or(raw, cfg.dark_surface),
                }
              } else {
                {
                  ..cfg,
                  light_surface: @StudioCore.parse_hex_or(
                    raw,
                    cfg.light_surface,
                  ),
                }
              }
            "ink" =>
              if cfg.is_dark {
                {
                  ..cfg,
                  dark_ink: @StudioCore.parse_hex_or(raw, cfg.dark_ink),
                }
              } else {
                {
                  ..cfg,
                  light_ink: @StudioCore.parse_hex_or(raw, cfg.light_ink),
                }
              }
            "accent" =>
              { ..cfg, accent: @StudioCore.parse_hex_or(raw, cfg.accent), }
            "success" =>
              { ..cfg, success: @StudioCore.parse_hex_or(raw, cfg.success), }
            "warning" =>
              { ..cfg, warning: @StudioCore.parse_hex_or(raw, cfg.warning), }
            "danger" =>
              { ..cfg, danger: @StudioCore.parse_hex_or(raw, cfg.danger), }
            "info" => { ..cfg, info: @StudioCore.parse_hex_or(raw, cfg.info), }
            _ => cfg
          }
          ctx.set(m.with_config(next_cfg, dh))
        }
        PinPaletteSlot(slot, hex) => {
          let next_pinned = m.config.pinned_slots.copy()
          next_pinned[slot] = hex
          ctx.set(m.with_config({ ..m.config, pinned_slots: next_pinned, }, dh))
        }
        UnpinPaletteSlot(slot) => {
          let next_pinned = m.config.pinned_slots.copy()
          next_pinned.remove(slot)
          ctx.set(m.with_config({ ..m.config, pinned_slots: next_pinned, }, dh))
        }
        UnpinAllSlots =>
          ctx.set(m.with_config({ ..m.config, pinned_slots: Map([]), }, dh))
        SetSpacingUnit(unit) => {
          let next_shape : @TailwindTokens.ThemeShape = {
            ..m.config.shape,
            spacing_unit: unit.max(2.0).min(8.0),
          }
          ctx.set(m.with_config({ ..m.config, shape: next_shape, }, dh))
        }
        SetRadiusStyle(raw) => {
          let next_shape : @TailwindTokens.ThemeShape = {
            ..m.config.shape,
            radius_style: @TailwindTokens.RadiusStyle::parse(raw),
          }
          ctx.set(
            m.with_config(
              { ..m.config, shape: next_shape, radius_overrides: Map([]), },
              dh,
            ),
          )
        }
        SetRadiusScale(scale) => {
          let clamped = scale.max(0.0).min(2.5)
          let next_shape : @TailwindTokens.ThemeShape = {
            ..m.config.shape,
            radius_scale: clamped,
          }
          ctx.set(m.with_config({ ..m.config, shape: next_shape, }, dh))
        }
        SetCornerCurve(raw) => {
          let curve = @TailwindTokens.CornerCurve::parse(raw).unwrap_or(
            @TailwindTokens.CornerCurve::Continuous,
          )
          let next_shape : @TailwindTokens.ThemeShape = {
            ..m.config.shape,
            corner_curve: curve,
          }
          ctx.set(m.with_config({ ..m.config, shape: next_shape, }, dh))
        }
        SetBorderWidth(bw) => {
          let next_shape : @TailwindTokens.ThemeShape = {
            ..m.config.shape,
            border_width: bw.max(0.0).min(4.0),
          }
          ctx.set(m.with_config({ ..m.config, shape: next_shape, }, dh))
        }
        SetShadowStrength(ss) => {
          let next_shape : @TailwindTokens.ThemeShape = {
            ..m.config.shape,
            shadow_strength: ss.max(0.0).min(3.0),
          }
          ctx.set(m.with_config({ ..m.config, shape: next_shape, }, dh))
        }
        SetSurfaceStyle(raw) => {
          let next_shape : @TailwindTokens.ThemeShape = {
            ..m.config.shape,
            surface: @TailwindTokens.SurfaceStyle::parse(raw),
          }
          ctx.set(m.with_config({ ..m.config, shape: next_shape, }, dh))
        }
        SetTexture(raw) => {
          let tex = @TailwindTokens.SurfaceTexture::parse(raw)
          let next_shape : @TailwindTokens.ThemeShape = {
            ..m.config.shape,
            texture: tex,
          }
          ctx.set(m.with_config({ ..m.config, shape: next_shape, }, dh))
        }
        SetFontSans(font_sans) => {
          let next_shape : @TailwindTokens.ThemeShape = {
            ..m.config.shape,
            font_sans,
          }
          ctx.set(m.with_config({ ..m.config, shape: next_shape, }, dh))
        }
        SetFontMono(font_mono) => {
          let next_shape : @TailwindTokens.ThemeShape = {
            ..m.config.shape,
            font_mono,
          }
          ctx.set(m.with_config({ ..m.config, shape: next_shape, }, dh))
        }
        SetTypeScale(ts) =>
          ctx.set(
            m.with_config(
              { ..m.config, type_scale: ts.max(0.85).min(1.25), },
              dh,
            ),
          )
        SetTypeLeading(tl) =>
          ctx.set(
            m.with_config(
              { ..m.config, type_leading: tl.max(1.2).min(1.8), },
              dh,
            ),
          )
        SetDuration(key, ms) => {
          let next = m.config.durations.copy()
          next[key] = ms.max(40.0).min(1000.0)
          ctx.set(m.with_config({ ..m.config, durations: next, }, dh))
        }
        // Web: the chips pick which spring the sliders edit (`ui.spring`).
        SetSpringPreset(kind) => ctx.set({ ..m, active_spring: kind, })
        SetSpringParam(idx, v) => {
          let key = active_spring_name(m)
          let (k0, d0, m0) = m.config.springs
            .get(key)
            .unwrap_or((320.0, 28.0, 0.9))
          let tuned = match idx {
            0 => (v.max(20.0).min(3000.0), d0, m0)
            1 => (k0, v.max(1.0).min(120.0), m0)
            _ => (k0, d0, v.max(0.2).min(5.0))
          }
          let next = m.config.springs.copy()
          next[key] = tuned
          ctx.set(m.with_config({ ..m.config, springs: next, }, dh))
        }
        StartRename(id) => {
          let mut name = ""
          for e in m.saved_themes {
            if e.id == id {
              name = e.name
            }
          }
          ctx.set({ ..m, renaming: Some((id, name)), })
        }
        EditRename(text) =>
          match m.renaming {
            Some((id, _)) => ctx.set({ ..m, renaming: Some((id, text)), })
            None => ctx.set(m)
          }
        CancelRename => ctx.set({ ..m, renaming: None, })
        CommitRename =>
          match m.renaming {
            Some((id, draft)) => {
              let name = draft.trim().to_owned()
              if name.is_empty() {
                ctx.set({ ..m, renaming: None, })
              } else {
                let mut was_active = false
                let next = m.saved_themes.map(fn(e) {
                  if e.id == id {
                    was_active = !m.dirty && e.name == m.config.name
                    { id: e.id, name, config: { ..e.config, name, }, }
                  } else {
                    e
                  }
                })
                let base = if was_active {
                  m.with_config({ ..m.config, name, }, dh, dirty=false)
                } else {
                  m
                }
                ctx.set({
                  ..base,
                  saved_themes: next,
                  renaming: None,
                  toast_title: "Library",
                  toast_text: "Renamed to \"\{name}\"",
                })
              }
            }
            None => ctx.set(m)
          }
        ViewportResized(w) => {
          // Only the chart scale depends on it; skip no-op re-renders.
          let snapped = (w / 4.0).round() * 4.0
          if snapped == m.viewport_w {
            ctx.set(m)
          } else {
            ctx.set({ ..m, viewport_w: snapped, })
          }
        }
        SetSheetStats(rules, bytes, ms) =>
          if m.sheet_rules == rules &&
            m.sheet_bytes == bytes &&
            m.sheet_ms == ms {
            ctx.set(m)
          } else {
            ctx.set({
              ..m,
              sheet_rules: rules,
              sheet_bytes: bytes,
              sheet_ms: ms,
            })
          }
        OpenSpringLab =>
          ctx.run_one(@UiNative.scroll_into_view(spring_lab_ref, margin=16.0))
        SetCvdMode(cvd_mode) =>
          ctx.set(m.with_config({ ..m.config, cvd_mode, }, dh))
        SetCvdSeverity(sev) =>
          ctx.set(
            m.with_config(
              { ..m.config, cvd_severity: sev.max(0.0).min(1.0), },
              dh,
            ),
          )
        SetTab(next_tab) => {
          match next_tab {
            Scales => visited_scales.val = true
            Gallery => visited_gallery.val = true
            Showcase => visited_showcase.val = true
          }
          ctx.set({ ..m, active_tab: next_tab, })
        }
        JumpToExport => {
          visited_scales.val = true
          ctx.set({
            ..m,
            active_tab: Scales,
            export_jump: m.export_jump + 1,
            toast_title: "Export & Share",
            toast_text: "Section 7 ready below — Copy MoonBit Spec or DesignSystemSpec JSON",
          })
        }
        ToggleSection(sec) => {
          let next = m.open_sections.copy()
          let cur = next.get(sec).unwrap_or(false)
          next[sec] = !cur
          ctx
          .set({ ..m, open_sections: next, })
          .run_one(
            @UiNative.configure_next_animation(
              @UiNative.anim_spring(stiffness=280.0, damping=28.0),
            ),
          )
        }
        CopyText(label, content) =>
          ctx.run_one(
            @UiNative.copy_clipboard(content, on_done=fn(_res) {
              ClipboardDone(label, "Copied \{label} to clipboard")
            }),
          )
        CopyExport(format) => {
          let (label, _ext, content) = export_payload(m, format)
          ctx.run_one(
            @UiNative.copy_clipboard(content, on_done=fn(_res) {
              ClipboardDone(label, "Copied \{label} to clipboard")
            }),
          )
        }
        DownloadExport(format) => {
          let (label, ext, content) = export_payload(m, format)
          let slug = @StudioCore.slugify(m.config.name)
          ctx.run_one(
            @UiNative.copy_clipboard(content, on_done=fn(_res) {
              ClipboardDone(
                "Prepared \{slug}.\{ext}",
                "Copied \{label} (\{slug}.\{ext}) to clipboard",
              )
            }),
          )
        }
        ClipboardDone(title, note) =>
          ctx.set({ ..m, toast_title: title, toast_text: note, })
        ClearToast => ctx.set({ ..m, toast_text: "", })
        ToggleChartHue(name) => {
          let next = m.chart_hidden_hues.copy()
          let hidden = next.get(name).unwrap_or(false)
          if hidden {
            next.remove(name)
          } else {
            next[name] = true
          }
          ctx.set({ ..m, chart_hidden_hues: next, })
        }
        InspectSwatch(hue, sw) =>
          ctx.set({ ..m, selected_swatch: Some((hue, sw)), })
        ClearSwatchInspector => ctx.set({ ..m, selected_swatch: None, })
        SetMatrixMode(matrix_mode) => ctx.set({ ..m, matrix_mode, })
        SelectMatrixCell(r, c) =>
          ctx.set({ ..m, selected_matrix_cell: (r, c), })
        SetTokenFilter(token_filter) => ctx.set({ ..m, token_filter, })
        SetExportFormat(export_format) => ctx.set({ ..m, export_format, })
        SetImportJson(import_json_text) => ctx.set({ ..m, import_json_text, })
        ImportThemeJson =>
          match m.config.import_from_json(m.import_json_text) {
            Some(next_cfg) =>
              ctx.set({
                ..m.with_config(next_cfg, dh, dirty=true),
                toast_title: "Import",
                toast_text: "Imported theme \"\{next_cfg.name}\"",
              })
            None =>
              ctx.set({
                ..m,
                toast_title: "Import Error",
                toast_text: "Invalid JSON — paste DesignSystemSpec or {name, accent} JSON.",
              })
          }
        GallerySetInput(s) => ctx.set({ ..m, gallery_input: s, })
        GallerySetEmail(s) => ctx.set({ ..m, gallery_email: s, })
        GalleryToggleRegion =>
          ctx.set({ ..m, gallery_region_open: !m.gallery_region_open, })
        GallerySetRegion(r) =>
          ctx.set({ ..m, gallery_region: r, gallery_region_open: false, })
        GalleryToggleWcag =>
          ctx.set({ ..m, gallery_checked_wcag: !m.gallery_checked_wcag, })
        GalleryToggleDark =>
          ctx.set({ ..m, gallery_checked_dark: !m.gallery_checked_dark, })
        GalleryToggleCorners =>
          ctx.set({ ..m, gallery_checked_corners: !m.gallery_checked_corners, })
        GallerySetRadio(v) => ctx.set({ ..m, gallery_radio: v, })
        GalleryToggleMotion =>
          ctx.set({ ..m, gallery_switch_motion: !m.gallery_switch_motion, })
        GalleryToggleAutosave =>
          ctx.set({ ..m, gallery_switch_autosave: !m.gallery_switch_autosave, })
        GallerySetSlider(v) => ctx.set({ ..m, gallery_slider: v, })
        GallerySetToggle(v) => ctx.set({ ..m, gallery_toggle: v, })
        GalleryToggleAccordion(id) =>
          ctx.set({
            ..m,
            gallery_accordion_open: if m.gallery_accordion_open == id {
              ""
            } else {
              id
            },
          })
        GallerySetDialogOpen(open) => {
          ignore(m.dialog_open_sig.set(open))
          ctx.set({ ..m, gallery_dialog_open: open, })
        }
        GallerySetDemoTab(gallery_demo_tab) =>
          ctx.set({ ..m, gallery_demo_tab, })
        GallerySetPage(gallery_page) => ctx.set({ ..m, gallery_page, })
        GalleryDismissAlert(id) => {
          let next = m.gallery_dismissed_alerts.copy()
          next[id] = true
          ctx.set({ ..m, gallery_dismissed_alerts: next, })
        }
        GalleryRestoreAlerts =>
          ctx.set({ ..m, gallery_dismissed_alerts: Map([]), })
        GallerySetTableFilter(gallery_table_filter) =>
          ctx.set({ ..m, gallery_table_filter, })
        GalleryToggleInvoice(id) => {
          let next = m.gallery_selected_invoices.copy()
          if next.get(id).unwrap_or(false) {
            next.remove(id)
          } else {
            next[id] = true
          }
          ctx.set({ ..m, gallery_selected_invoices: next, })
        }
        GallerySimulateProgress => {
          let next_val = if m.gallery_slider >= 95.0 {
            25.0
          } else {
            (m.gallery_slider + 18.0).min(100.0)
          }
          ctx.set({ ..m, gallery_slider: next_val, })
        }
        GalleryShowToast(toast_title, toast_text) =>
          ctx.set({ ..m, toast_title, toast_text, })
        ShowcaseSetScreen(showcase_screen) => ctx.set({ ..m, showcase_screen, })
        ShowcaseToggleWindowActive =>
          ctx.set({ ..m, showcase_window_active: !m.showcase_window_active, })
        ShowcaseSelectThread(showcase_active_thread) =>
          ctx.set({ ..m, showcase_active_thread, })
        ShowcaseToggleTool =>
          ctx.set({ ..m, showcase_tool_open: !m.showcase_tool_open, })
        ShowcaseSetApproval(showcase_approval) =>
          ctx.set({
            ..m,
            showcase_approval,
            toast_title: "Patch Review",
            toast_text: "Edit proposal " + showcase_approval,
          })
        ShowcaseSetComposer(showcase_composer) =>
          ctx.set({ ..m, showcase_composer, })
        ShowcaseSendMessage => {
          let msg_text = m.showcase_composer.trim().to_owned()
          if msg_text.is_empty() {
            ctx.set(m)
          } else {
            let next = m.showcase_sent_messages.copy()
            next.push(msg_text)
            ctx.set({
              ..m,
              showcase_composer: "",
              showcase_sent_messages: next,
            })
          }
        }
        ShowcaseSetDashNav(showcase_dash_nav) =>
          ctx.set({ ..m, showcase_dash_nav, })
        ShowcaseSetInviteEmail(showcase_invite_email) =>
          ctx.set({ ..m, showcase_invite_email, })
        ShowcaseSendInvite => {
          let em = m.showcase_invite_email.trim().to_owned()
          if em.is_empty() {
            ctx.set(m)
          } else {
            ctx.set({
              ..m,
              showcase_invite_email: "",
              toast_title: "Invite Sent",
              toast_text: "Invited \{em} to HOLT workspace",
            })
          }
        }
      }
    },
    subscriptions=fn(_m, _props) {
      [
        @UiNative.dimensions_sub(
          hub,
          fn(d) { ViewportResized(d.width) },
          key="viewport",
        ),
        @Ui.SubItem::make_sync("studio-dispatch", fn(emit) {
          dispatch_ref.val = emit
          fn() { dispatch_ref.val = fn(_) { () } }
        }),
      ]
    },
    view=fn(ctx, m) {
      // Rail and shell share the "chrome" scope (theme colours, stock shape);
      // the Gallery / Showcase bodies re-scope to "preview" below.
      @UiNative.theme_scope(
        "chrome",
        class="flex flex-row w-full h-full bg-background text-foreground",
        testid="studio-shell",
        [
          ctx.child_on(
            sidebar_comp,
            { model: m, },
            on_emit=forward_msg,
            key="sidebar",
          ),
          render_workspace(ctx, m, scales_slot, gallery_slot, showcase_slot),
        ],
      )
    },
  )
}
