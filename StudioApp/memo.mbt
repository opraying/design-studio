///|
/// Structural subtree memoization for `StudioApp` using `@Ui.UiEmitComp` with
/// exact `props_eq` predicates and `bind_child_opt` parked tab slots.
///
/// Guarantees:
/// - Unchanged subtrees (sidebar, header, KPI strip, sibling gallery/scales cards)
///   short-circuit in `O(1)` via `@Ui`'s `cached_render` when unrelated state toggles.
/// - Warm `keep_alive` tab switches unpark bound tab components and hit `cached_render`
///   without re-evaluating `ViewNode` builders.
/// - Every `props_eq` checks the exact state slice read by its view (using `physical_equal`
///   on immutable/copy-on-write fields and value equality on primitives), preventing any stale UI.

///|
fn[P] memo_section(
  name : String,
  props_eq : (P, P) -> Bool,
  render : (@Ui.ViewCtx[P], P) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv],
) -> @Ui.UiEmitComp[P, Unit, StudioMsg, StudioMsg, @Ui.NoEnv] {
  @UiNative.emit_component(
    name,
    init=fn(ctx) { ctx.set(()) },
    update=fn(ctx, msg) { ctx.emit(msg) },
    view=fn(ctx, _) { render(ctx, ctx.props()) },
    props_eq~,
  )
}

///|
fn forward_msg(msg : StudioMsg) -> StudioMsg? {
  Some(msg)
}

///|
fn swatch_opt_eq(
  a : (String, @StudioCore.SwatchInfo)?,
  b : (String, @StudioCore.SwatchInfo)?,
) -> Bool {
  match (a, b) {
    (None, None) => true
    (Some((ha, sa)), Some((hb, sb))) =>
      ha == hb &&
      sa.step == sb.step &&
      sa.hex == sb.hex &&
      sa.on_hex == sb.on_hex
    _ => false
  }
}

///|
// ── Sidebar & Workspace Chrome ────────────────────────────────────────────────

///|
priv struct SidebarProps {
  model : StudioModel
}

///|

///|
priv struct SidebarStatusPillsProps {
  sheet_rules : Int32
  sheet_bytes : Int32
  compute_ms : Double
}

///|
let sidebar_status_pills_comp : @Ui.UiEmitComp[
  SidebarStatusPillsProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "StudioSidebarStatusPills",
  fn(a, b) {
    a.sheet_rules == b.sheet_rules &&
    a.sheet_bytes == b.sheet_bytes &&
    a.compute_ms == b.compute_ms
  },
  fn(_ctx, p) {
    render_sidebar_status_pills(p.sheet_rules, p.sheet_bytes, p.compute_ms)
  },
)

///|
fn sidebar_body_props_eq(a : SidebarProps, b : SidebarProps) -> Bool {
  let ma = a.model
  let mb = b.model
  physical_equal(ma.config, mb.config) &&
  physical_equal(ma.snapshot, mb.snapshot) &&
  ma.active_preset_id == mb.active_preset_id &&
  physical_equal(ma.open_sections, mb.open_sections) &&
  physical_equal(ma.saved_themes, mb.saved_themes) &&
  ma.dirty == mb.dirty &&
  ma.studio_dark == mb.studio_dark &&
  ma.active_spring == mb.active_spring &&
  ma.renaming == mb.renaming
}

///|
let sidebar_body_comp : @Ui.UiEmitComp[
  SidebarProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section("StudioSidebarBody", sidebar_body_props_eq, fn(ctx, p) {
  render_sidebar_body(ctx, p.model)
})

///|
fn sidebar_props_eq(a : SidebarProps, b : SidebarProps) -> Bool {
  sidebar_body_props_eq(a, b) &&
  a.model.compute_ms == b.model.compute_ms &&
  a.model.sheet_rules == b.model.sheet_rules &&
  a.model.sheet_bytes == b.model.sheet_bytes &&
  a.model.sheet_ms == b.model.sheet_ms &&
  (a.model.viewport_w < 900.0) == (b.model.viewport_w < 900.0)
}

///|
let sb_presets_body_comp : @Ui.UiEmitComp[
  Unit,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section("StudioSidebarPresets", fn(_, _) { true }, fn(_ctx, _) {
  let presets = @StudioCore.builtin_presets()
  @UiNative.box(key="sb-presets-static", class="flex flex-col gap-2.5", [
    sb_eyebrow("Signature styles"),
    sb_signature_presets(presets),
    sb_eyebrow("HOLT families"),
    sb_holt_presets(presets),
    sb_eyebrow("Studio presets"),
    sb_studio_presets(presets),
  ])
})

///|
let sidebar_comp : @Ui.UiEmitComp[
  SidebarProps,
  @UiKitAuthoring.KitEnvRef,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = @UiNative.emit_component(
  "StudioSidebar",
  init=fn(ctx) { ctx.set(ctx.props().model.chrome_env_ref) },
  update=fn(ctx, msg) { ctx.emit(msg) },
  shares=[@UiKitAuthoring.kit_env_share(fn(r) { Some(r) })],
  view=fn(ctx, _env_ref) { render_sidebar(ctx, ctx.props().model) },
  props_eq=sidebar_props_eq,
)

///|
priv struct HeaderProps {
  active_tab : StudioTab
  theme_name : String
  saved_themes : Array[SavedThemeEntry]
  dirty : Bool
}

///|
fn header_props_eq(a : HeaderProps, b : HeaderProps) -> Bool {
  a.active_tab == b.active_tab &&
  a.theme_name == b.theme_name &&
  physical_equal(a.saved_themes, b.saved_themes) &&
  a.dirty == b.dirty
}

///|
let workspace_header_comp : @Ui.UiEmitComp[
  HeaderProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section("StudioHeader", header_props_eq, fn(_ctx, p) {
  render_workspace_header(p.active_tab, p.theme_name, p.saved_themes, p.dirty)
})

///|
priv struct KpiStripProps {
  snapshot : @StudioCore.StudioSnapshot
  target : @TailwindTokens.ContrastTarget
  enforce_wcag : Bool
  sheet_rules : Int32
  sheet_bytes : Int32
  sheet_ms : Double
  narrow : Bool
}

///|
fn kpi_strip_props_eq(a : KpiStripProps, b : KpiStripProps) -> Bool {
  physical_equal(a.snapshot, b.snapshot) &&
  a.target == b.target &&
  a.enforce_wcag == b.enforce_wcag &&
  a.sheet_rules == b.sheet_rules &&
  a.sheet_bytes == b.sheet_bytes &&
  a.sheet_ms == b.sheet_ms &&
  a.narrow == b.narrow
}

///|
let kpi_strip_comp : @Ui.UiEmitComp[
  KpiStripProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section("StudioKpiStrip", kpi_strip_props_eq, fn(_ctx, p) {
  render_kpi_strip_from(
    p.snapshot,
    p.target,
    p.enforce_wcag,
    p.sheet_rules,
    p.sheet_bytes,
    p.sheet_ms,
    narrow=p.narrow,
  )
})

///|
// ── Scales Tab & Memoized Sections ────────────────────────────────────────────

///|
priv struct ScalesSec1Props {
  snapshot : @StudioCore.StudioSnapshot
  chart_hidden_hues : Map[String, Bool]
  viewport_w : Double
}

///|
let scales_sec1_comp : @Ui.UiEmitComp[
  ScalesSec1Props,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "ScalesSec1",
  fn(a, b) {
    physical_equal(a.snapshot, b.snapshot) &&
    physical_equal(a.chart_hidden_hues, b.chart_hidden_hues) &&
    scales_chart_scale(a.viewport_w) == scales_chart_scale(b.viewport_w)
  },
  fn(_ctx, p) {
    render_scales_sec1(p.snapshot, p.chart_hidden_hues, p.viewport_w)
  },
)

///|
let scales_sec2_head_comp : @Ui.UiEmitComp[
  Unit,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section("ScalesSec2Head", fn(_, _) { true }, fn(_ctx, _) {
  render_scales_sec2_head()
})

///|
priv struct ScalesHueHeaderProps {
  snapshot : @StudioCore.StudioSnapshot
  narrow : Bool
}

///|
let scales_hue_header_comp : @Ui.UiEmitComp[
  ScalesHueHeaderProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "ScalesHueHeader",
  fn(a, b) { physical_equal(a.snapshot, b.snapshot) && a.narrow == b.narrow },
  fn(_ctx, p) { render_scales_hue_header(p.snapshot, narrow=p.narrow) },
)

///|
priv struct ScalesHueRowProps {
  hue : @StudioCore.HueRamp
  selected_step : String?
  narrow : Bool
}

///|
let scales_hue_row_comp : @Ui.UiEmitComp[
  ScalesHueRowProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "ScalesHueRow",
  fn(a, b) {
    physical_equal(a.hue, b.hue) &&
    a.selected_step == b.selected_step &&
    a.narrow == b.narrow
  },
  fn(_ctx, p) { render_scales_hue_row(p.hue, p.selected_step, narrow=p.narrow) },
)

///|
priv struct ScalesMatrixProps {
  model : StudioModel
}

///|
let scales_matrix_comp : @Ui.UiEmitComp[
  ScalesMatrixProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "ScalesMatrix",
  fn(a, b) {
    physical_equal(a.model.snapshot, b.model.snapshot) &&
    a.model.matrix_mode == b.model.matrix_mode &&
    a.model.selected_matrix_cell == b.model.selected_matrix_cell
  },
  fn(_ctx, p) { render_matrix_section(p.model) },
)

///|
priv struct ScalesPreviewProps {
  model : StudioModel
}

///|
let scales_preview_comp : @Ui.UiEmitComp[
  ScalesPreviewProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "ScalesPreview",
  fn(a, b) { physical_equal(a.model.snapshot, b.model.snapshot) },
  fn(_ctx, p) { render_live_component_preview(p.model) },
)

///|
priv struct ScalesTokensProps {
  model : StudioModel
}

///|
let scales_tokens_comp : @Ui.UiEmitComp[
  ScalesTokensProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "ScalesTokens",
  fn(a, b) {
    physical_equal(a.model.snapshot, b.model.snapshot) &&
    a.model.token_filter == b.model.token_filter
  },
  fn(ctx, p) { render_tokens_section(ctx, p.model) },
)

///|
priv struct ScalesAuditProps {
  model : StudioModel
}

///|
let scales_audit_comp : @Ui.UiEmitComp[
  ScalesAuditProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "ScalesAudit",
  fn(a, b) { physical_equal(a.model.snapshot, b.model.snapshot) },
  fn(_ctx, p) { render_audit_section(p.model) },
)

///|
priv struct ScalesExportProps {
  model : StudioModel
}

///|
let scales_export_comp : @Ui.UiEmitComp[
  ScalesExportProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "ScalesExport",
  fn(a, b) {
    physical_equal(a.model.snapshot, b.model.snapshot) &&
    physical_equal(a.model.config, b.model.config) &&
    a.model.export_format == b.model.export_format &&
    a.model.import_json_text == b.model.import_json_text
  },
  fn(ctx, p) { render_export_section(ctx, p.model) },
)

///|
priv struct ScalesTabProps {
  model : StudioModel
}

///|
fn scales_tab_props_eq(a : ScalesTabProps, b : ScalesTabProps) -> Bool {
  let ma = a.model
  let mb = b.model
  physical_equal(ma.snapshot, mb.snapshot) &&
  physical_equal(ma.config, mb.config) &&
  physical_equal(ma.chart_hidden_hues, mb.chart_hidden_hues) &&
  swatch_opt_eq(ma.selected_swatch, mb.selected_swatch) &&
  ma.matrix_mode == mb.matrix_mode &&
  ma.selected_matrix_cell == mb.selected_matrix_cell &&
  ma.token_filter == mb.token_filter &&
  ma.export_format == mb.export_format &&
  ma.import_json_text == mb.import_json_text &&
  (ma.viewport_w < 900.0) == (mb.viewport_w < 900.0) &&
  scales_chart_scale(ma.viewport_w) == scales_chart_scale(mb.viewport_w)
}

///|
let scales_tab_comp : @Ui.UiEmitComp[
  ScalesTabProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section("ScalesTab", scales_tab_props_eq, fn(ctx, p) {
  @UiNative.with_keep_alive(
    @UiNative.box(class="flex flex-col", key="tab-body-scales", [
      render_scales_tab(ctx, p.model),
    ]),
  )
})

///|
// ── Gallery Tab & Memoized Sections ───────────────────────────────────────────

///|
priv struct GalSnapProps {
  snapshot : @StudioCore.StudioSnapshot
  dispatch_ref : Ref[(StudioMsg) -> Unit]
  narrow : Bool
}

///|
priv struct GalSnapCfgProps {
  model : StudioModel
}

///|
let gal_hero_comp : @Ui.UiEmitComp[
  GalSnapCfgProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "GalHero",
  fn(a, b) {
    physical_equal(a.model.snapshot, b.model.snapshot) &&
    physical_equal(a.model.config, b.model.config) &&
    a.model.active_preset_id == b.model.active_preset_id &&
    (a.model.viewport_w < 900.0) == (b.model.viewport_w < 900.0)
  },
  fn(ctx, p) { gal_hero(ctx, p.model, p.model.snapshot.design) },
)

///|
let gal_buttons_comp : @Ui.UiEmitComp[
  GalSnapProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "GalButtons",
  fn(a, b) { physical_equal(a.snapshot, b.snapshot) },
  fn(ctx, p) { gal_buttons(ctx, p.dispatch_ref) },
)

///|
let gal_forms_head_comp : @Ui.UiEmitComp[
  Unit,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section("GalFormsHead", fn(_, _) { true }, fn(_ctx, _) {
  gal_forms_head()
})

///|
priv struct GalFormsInputsProps {
  gallery_input : String
  gallery_email : String
  gallery_region : String
  gallery_region_open : Bool
}

///|
let gal_forms_inputs_comp : @Ui.UiEmitComp[
  GalFormsInputsProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "GalFormsInputs",
  fn(a, b) {
    a.gallery_input == b.gallery_input &&
    a.gallery_email == b.gallery_email &&
    a.gallery_region == b.gallery_region &&
    a.gallery_region_open == b.gallery_region_open
  },
  fn(_ctx, p) {
    gal_forms_inputs(
      p.gallery_input,
      p.gallery_email,
      p.gallery_region,
      p.gallery_region_open,
    )
  },
)

///|
priv struct GalFormsChecksProps {
  wcag : Bool
  dark : Bool
  corners : Bool
  radio : String
}

///|
let gal_forms_checks_comp : @Ui.UiEmitComp[
  GalFormsChecksProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "GalFormsChecks",
  fn(a, b) {
    a.wcag == b.wcag &&
    a.dark == b.dark &&
    a.corners == b.corners &&
    a.radio == b.radio
  },
  fn(_ctx, p) { gal_forms_checks(p.wcag, p.dark, p.corners, p.radio) },
)

///|
priv struct GalFormsSwitchesProps {
  motion : Bool
  autosave : Bool
}

///|
let gal_forms_switches_comp : @Ui.UiEmitComp[
  GalFormsSwitchesProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "GalFormsSwitches",
  fn(a, b) { a.motion == b.motion && a.autosave == b.autosave },
  fn(_ctx, p) { gal_forms_switches(p.motion, p.autosave) },
)

///|
priv struct GalFormsSliderProps {
  snapshot : @StudioCore.StudioSnapshot
  slider : Double
  dispatch_ref : Ref[(StudioMsg) -> Unit]
}

///|
let gal_forms_slider_comp : @Ui.UiEmitComp[
  GalFormsSliderProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "GalFormsSlider",
  fn(a, b) { physical_equal(a.snapshot, b.snapshot) && a.slider == b.slider },
  fn(ctx, p) { gal_forms_slider(ctx, p.dispatch_ref, p.slider) },
)

///|
priv struct GalFormsProps {
  model : StudioModel
}

///|
let gal_forms_comp : @Ui.UiEmitComp[
  GalFormsProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "GalForms",
  fn(a, b) {
    let ma = a.model
    let mb = b.model
    physical_equal(ma.snapshot, mb.snapshot) &&
    ma.gallery_input == mb.gallery_input &&
    ma.gallery_email == mb.gallery_email &&
    ma.gallery_region == mb.gallery_region &&
    ma.gallery_region_open == mb.gallery_region_open &&
    ma.gallery_checked_wcag == mb.gallery_checked_wcag &&
    ma.gallery_checked_dark == mb.gallery_checked_dark &&
    ma.gallery_checked_corners == mb.gallery_checked_corners &&
    ma.gallery_radio == mb.gallery_radio &&
    ma.gallery_switch_motion == mb.gallery_switch_motion &&
    ma.gallery_switch_autosave == mb.gallery_switch_autosave &&
    ma.gallery_slider == mb.gallery_slider
  },
  fn(ctx, p) { gal_forms(ctx, p.model) },
)

///|
let gal_typography_comp : @Ui.UiEmitComp[
  GalSnapCfgProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "GalTypography",
  fn(a, b) {
    physical_equal(a.model.snapshot, b.model.snapshot) &&
    physical_equal(a.model.config, b.model.config)
  },
  fn(_ctx, p) { gal_typography(p.model, p.model.snapshot.design) },
)

///|
let gal_elevation_comp : @Ui.UiEmitComp[
  GalSnapCfgProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "GalElevation",
  fn(a, b) {
    physical_equal(a.model.snapshot, b.model.snapshot) &&
    physical_equal(a.model.config, b.model.config) &&
    (a.model.viewport_w < 900.0) == (b.model.viewport_w < 900.0)
  },
  fn(_ctx, p) { gal_elevation(p.model, p.model.snapshot.design) },
)

///|
let gal_shape_comp : @Ui.UiEmitComp[
  GalSnapCfgProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "GalShape",
  fn(a, b) {
    physical_equal(a.model.snapshot, b.model.snapshot) &&
    physical_equal(a.model.config, b.model.config) &&
    (a.model.viewport_w < 900.0) == (b.model.viewport_w < 900.0)
  },
  fn(_ctx, p) { gal_shape(p.model, p.model.snapshot.design) },
)

///|
let gal_motion_comp : @Ui.UiEmitComp[
  GalSnapProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "GalMotion",
  fn(a, b) { physical_equal(a.snapshot, b.snapshot) },
  fn(ctx, p) { gal_motion(ctx, p.dispatch_ref, p.snapshot.design) },
)

///|
priv struct GalNavProps {
  model : StudioModel
}

///|
let gal_navigation_comp : @Ui.UiEmitComp[
  GalNavProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "GalNavigation",
  fn(a, b) {
    a.model.gallery_demo_tab == b.model.gallery_demo_tab &&
    a.model.gallery_accordion_open == b.model.gallery_accordion_open &&
    a.model.gallery_page == b.model.gallery_page &&
    (a.model.viewport_w < 900.0) == (b.model.viewport_w < 900.0)
  },
  fn(_ctx, p) { gal_navigation(p.model) },
)

///|
priv struct GalOverlaysProps {
  model : StudioModel
}

///|
let gal_overlays_comp : @Ui.UiEmitComp[
  GalOverlaysProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "GalOverlays",
  fn(a, b) {
    physical_equal(a.model.snapshot, b.model.snapshot) &&
    a.model.gallery_slider == b.model.gallery_slider &&
    physical_equal(
      a.model.gallery_dismissed_alerts,
      b.model.gallery_dismissed_alerts,
    )
  },
  fn(ctx, p) { gal_overlays(ctx, p.model) },
)

///|
let gal_cards_comp : @Ui.UiEmitComp[
  GalSnapProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "GalCards",
  fn(a, b) { physical_equal(a.snapshot, b.snapshot) && a.narrow == b.narrow },
  fn(ctx, p) { gal_cards(ctx, p.dispatch_ref, narrow=p.narrow) },
)

///|
priv struct GalTableProps {
  model : StudioModel
}

///|
let gal_table_comp : @Ui.UiEmitComp[
  GalTableProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section(
  "GalTable",
  fn(a, b) {
    physical_equal(a.model.snapshot, b.model.snapshot) &&
    a.model.gallery_table_filter == b.model.gallery_table_filter &&
    physical_equal(
      a.model.gallery_selected_invoices,
      b.model.gallery_selected_invoices,
    ) &&
    (a.model.viewport_w < 900.0) == (b.model.viewport_w < 900.0)
  },
  fn(ctx, p) { gal_table(ctx, p.model) },
)

///|
priv struct GalleryTabProps {
  model : StudioModel
}

///|
fn gallery_tab_props_eq(a : GalleryTabProps, b : GalleryTabProps) -> Bool {
  let ma = a.model
  let mb = b.model
  physical_equal(ma.snapshot, mb.snapshot) &&
  physical_equal(ma.config, mb.config) &&
  ma.active_preset_id == mb.active_preset_id &&
  ma.gallery_input == mb.gallery_input &&
  ma.gallery_email == mb.gallery_email &&
  ma.gallery_region == mb.gallery_region &&
  ma.gallery_region_open == mb.gallery_region_open &&
  ma.gallery_checked_wcag == mb.gallery_checked_wcag &&
  ma.gallery_checked_dark == mb.gallery_checked_dark &&
  ma.gallery_checked_corners == mb.gallery_checked_corners &&
  ma.gallery_radio == mb.gallery_radio &&
  ma.gallery_switch_motion == mb.gallery_switch_motion &&
  ma.gallery_switch_autosave == mb.gallery_switch_autosave &&
  ma.gallery_slider == mb.gallery_slider &&
  ma.gallery_toggle == mb.gallery_toggle &&
  ma.gallery_accordion_open == mb.gallery_accordion_open &&
  ma.gallery_demo_tab == mb.gallery_demo_tab &&
  ma.gallery_page == mb.gallery_page &&
  physical_equal(ma.gallery_dismissed_alerts, mb.gallery_dismissed_alerts) &&
  ma.gallery_table_filter == mb.gallery_table_filter &&
  physical_equal(ma.gallery_selected_invoices, mb.gallery_selected_invoices) &&
  (ma.viewport_w < 900.0) == (mb.viewport_w < 900.0)
}

///|
let gallery_tab_comp : @Ui.UiEmitComp[
  GalleryTabProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section("GalleryTab", gallery_tab_props_eq, fn(ctx, p) {
  @UiNative.with_keep_alive(
    @UiNative.theme_scope(
      "preview",
      class="flex flex-col text-label",
      key="tab-body-gallery",
      [render_gallery_tab(ctx, p.model)],
    ),
  )
})

///|
// ── Showcase Tab ──────────────────────────────────────────────────────────────

///|
priv struct ShowcaseTabProps {
  model : StudioModel
}

///|
fn showcase_tab_props_eq(a : ShowcaseTabProps, b : ShowcaseTabProps) -> Bool {
  let ma = a.model
  let mb = b.model
  physical_equal(ma.snapshot, mb.snapshot) &&
  physical_equal(ma.config, mb.config) &&
  ma.showcase_screen == mb.showcase_screen &&
  ma.showcase_window_active == mb.showcase_window_active &&
  ma.showcase_active_thread == mb.showcase_active_thread &&
  ma.showcase_tool_open == mb.showcase_tool_open &&
  ma.showcase_approval == mb.showcase_approval &&
  ma.showcase_composer == mb.showcase_composer &&
  physical_equal(ma.showcase_sent_messages, mb.showcase_sent_messages) &&
  ma.showcase_dash_nav == mb.showcase_dash_nav &&
  ma.showcase_invite_email == mb.showcase_invite_email &&
  (ma.viewport_w < 1180.0) == (mb.viewport_w < 1180.0)
}

///|
let showcase_tab_comp : @Ui.UiEmitComp[
  ShowcaseTabProps,
  Unit,
  StudioMsg,
  StudioMsg,
  @Ui.NoEnv,
] = memo_section("ShowcaseTab", showcase_tab_props_eq, fn(_ctx, p) {
  @UiNative.with_keep_alive(
    @UiNative.theme_scope(
      "preview",
      class="flex flex-col text-label",
      key="tab-body-showcase",
      [render_showcase_tab(p.model, p.model.snapshot.design)],
    ),
  )
})
