///|
/// Pure Design System Studio engine (`native+js`, zero FFI):
/// OKLCH + WCAG/APCA surface solver, 6-hue 50–900 accessible ramps,
/// Naive HSL vs OKLCH step-500 comparison + L* spread, 12-slot HOLT SemanticPalette,
/// Solid Fill Solver cards, semantic audit rows, 5 Signature Styles, 4 HOLT Families,
/// and classic Studio presets.

///|
pub(all) struct StudioConfig {
  name : String
  preset_id : String
  accent : @Colors.Color
  success : @Colors.Color
  warning : @Colors.Color
  danger : @Colors.Color
  info : @Colors.Color
  light_surface : @Colors.Color
  light_ink : @Colors.Color
  dark_surface : @Colors.Color
  dark_ink : @Colors.Color
  contrast : Double
  is_dark : Bool
  enforce_wcag : Bool
  target : @TailwindTokens.ContrastTarget
  shape : @TailwindTokens.ThemeShape
  radius_overrides : Map[String, Double]
  durations : Map[String, Double]
  springs : Map[String, (Double, Double, Double)]
  type_scale : Double
  type_leading : Double
  pinned_slots : Map[String, String]
  cvd_mode : String
  cvd_severity : Double
}

///|
pub(all) struct StudioPreset {
  id : String
  category : String
  name : String
  tagline : String
  accent_hex : String
  surface_hex : String
  swatches : Array[String]
  config : StudioConfig
}

///|
pub(all) struct SwatchInfo {
  step : String
  hex : String
  on_hex : String
  oklch_l : Double
  oklch_c : Double
  oklch_h : Double
  lab_l : Double
  wcag : Double
  apca : Double
  level : String
}

///|
pub(all) struct HueRamp {
  name : String
  seed_hex : String
  accessible : Array[SwatchInfo]
  naive_hsl : Array[SwatchInfo]
}

///|
pub(all) struct Step500Pair {
  name : String
  naive : SwatchInfo
  oklch : SwatchInfo
}

///|
pub(all) struct FillSolverInfo {
  name : String
  seed_hex : String
  fill_hex : String
  on_hex : String
  wcag : Double
  apca : Double
  adjusted : Bool
  /// A plain WCAG 2.1 ratio race on the raw seed would have picked black text
  /// (Web `wcag21PicksBlack`): a white on-colour was kept on purpose.
  wcag21_picks_black : Bool
}

///|
pub(all) struct AuditRow {
  pair : String
  fg_hex : String
  bg_hex : String
  wcag : Double
  apca : Double
  level : String
  required : Double
  passed : Bool
}

///|
pub(all) struct StudioSnapshot {
  config : StudioConfig
  design : @TailwindTokens.DesignSystemSpec
  semantic_design : @TailwindTokens.DesignSystemSpec
  chrome_design : @TailwindTokens.DesignSystemSpec
  surface_hex : String
  ink_hex : String
  hues : Array[HueRamp]
  step500_pairs : Array[Step500Pair]
  oklch_l_spread : Double
  hsl_l_spread : Double
  semantic_slots : Array[(String, String, String)]
  fills : Array[FillSolverInfo]
  accent_matrix : Array[Array[(Double, Double)]]
  token_entries : Array[(String, String, String, Double)]
  token_count : Int32
  audits : Array[AuditRow]
  audit_passed : Int32
  audit_total : Int32
}

///|
fn round1(x : Double) -> Double {
  (x * 10.0).round() / 10.0
}

///|
fn round2(x : Double) -> Double {
  (x * 100.0).round() / 100.0
}

///|
pub fn parse_hex_or(raw : String, fallback : @Colors.Color) -> @Colors.Color {
  match @Colors.Color::parse(raw.trim().to_owned()) {
    Some(c) => c
    None => fallback
  }
}

///|
pub fn slugify(s : String) -> String {
  let out = StringBuilder()
  let mut dash = false
  let mut len = 0
  for ch in s.to_lower() {
    if (ch >= 'a' && ch <= 'z') || (ch >= '0' && ch <= '9') {
      out.write_char(ch)
      dash = false
      len = len + 1
    } else if !dash && len > 0 {
      out.write_char('-')
      dash = true
      len = len + 1
    }
  }
  let r = out.to_string()
  let trimmed = if r.has_suffix("-") {
    r.clamped_view(start=0, end=r.length() - 1).to_owned()
  } else {
    r
  }
  if trimmed.is_empty() {
    "studio-theme"
  } else {
    trimmed
  }
}

///|
fn level_str(l : @ColorsDesign.WcagLevel) -> String {
  match l {
    @ColorsDesign.WcagLevel::Aaa => "AAA"
    @ColorsDesign.WcagLevel::Aa => "AA"
    @ColorsDesign.WcagLevel::AaLarge => "AA-Large"
    @ColorsDesign.WcagLevel::Fail => "Fail"
  }
}

///|
pub fn contrast_text_hex(bg : @Colors.Color) -> String {
  let white = @Colors.Color::rgb(r=255, g=255, b=255)
  let ink = @Colors.Color::rgb(r=16, g=16, b=20)
  let b = bg.to_rgba()
  let wr = white.to_rgba()
  let ir = ink.to_rgba()
  let wcag_w = @ColorsDesign.wcag_contrast(wr, b)
  let wcag_i = @ColorsDesign.wcag_contrast(ir, b)
  if wcag_w < 3.0 && wcag_i >= 4.5 {
    return ink.to_hex().to_lower()
  }
  if wcag_i < 3.0 && wcag_w >= 4.5 {
    return white.to_hex().to_lower()
  }
  if @ColorsDesign.contrast_apca(text=wr, bg=b).abs() >=
    @ColorsDesign.contrast_apca(text=ir, bg=b).abs() {
    white.to_hex().to_lower()
  } else {
    ink.to_hex().to_lower()
  }
}

///|
fn round3(x : Double) -> Double {
  (x * 1000.0).round() / 1000.0
}

///|
fn parse_cvd_mode(mode : String) -> @ColorsDesign.ColorVisionDeficiency? {
  match mode.trim().to_lower() {
    "protanopia" => Some(@ColorsDesign.ColorVisionDeficiency::Protanopia)
    "deuteranopia" => Some(@ColorsDesign.ColorVisionDeficiency::Deuteranopia)
    "tritanopia" => Some(@ColorsDesign.ColorVisionDeficiency::Tritanopia)
    "achromatopsia" => Some(@ColorsDesign.ColorVisionDeficiency::Achromatopsia)
    _ => None
  }
}

///|
pub fn apply_cvd_color(
  c : @Colors.Color,
  mode : String,
  severity : Double,
) -> @Colors.Color {
  if severity <= 0.0 || c.a() == 0 {
    return c
  }
  match parse_cvd_mode(mode) {
    Some(cvd) => {
      let sim = @ColorsDesign.simulate_cvd(
        c.to_rgba(),
        cvd,
        severity=severity.max(0.0).min(1.0),
      )
      @Colors.Color::from_rgba(sim).set_alpha(c.a())
    }
    None => c
  }
}

///|
pub fn cvd_previews(hex : String) -> Array[(String, String, String)] {
  let c = parse_hex_or(hex, @Colors.Color::rgb(r=128, g=128, b=128))
  let entries : Array[(String, @Colors.Color)] = [
    ("Protanopia", apply_cvd_color(c, "protanopia", 1.0)),
    ("Deuteranopia", apply_cvd_color(c, "deuteranopia", 1.0)),
    ("Tritanopia", apply_cvd_color(c, "tritanopia", 1.0)),
    ("Achromatopsia", apply_cvd_color(c, "achromatopsia", 1.0)),
  ]
  entries.map(fn(p) { (p.0, p.1.to_hex().to_lower(), contrast_text_hex(p.1)) })
}

///|
fn wcag_level_str_of_ratio(r : Double) -> String {
  if r >= 7.0 {
    "AAA"
  } else if r >= 4.5 {
    "AA"
  } else if r >= 3.0 {
    "AA-Large"
  } else {
    "Fail"
  }
}

///|
fn swatch_from_color_with_bg(
  step : String,
  c : @Colors.Color,
  bg_rgba : @Colors.Rgba,
) -> SwatchInfo {
  let rgba = c.to_rgba()
  let ok = rgba.to_oklch()
  let lab = rgba.to_lab()
  let wcag = @ColorsDesign.wcag_contrast(rgba, bg_rgba)
  {
    step,
    hex: c.to_hex().to_lower(),
    on_hex: contrast_text_hex(c),
    oklch_l: round1(ok.l),
    oklch_c: round3(ok.c),
    oklch_h: round1(ok.h),
    lab_l: round1(lab.l),
    wcag: round2(wcag),
    apca: round1(@ColorsDesign.contrast_apca(text=rgba, bg=bg_rgba)),
    level: wcag_level_str_of_ratio(wcag),
  }
}

///|
fn swatch_from_accessible_step(
  step : @ColorsDesign.AccessibleScaleStep,
) -> SwatchInfo {
  {
    step: step.name,
    hex: step.color.to_hex().to_lower(),
    on_hex: contrast_text_hex(step.color),
    oklch_l: round1(step.oklch_l),
    oklch_c: round3(step.oklch_c),
    oklch_h: round1(step.oklch_h),
    lab_l: round1(step.lab_l),
    wcag: round2(step.wcag_vs_bg),
    apca: round1(step.apca_vs_bg),
    level: level_str(step.level),
  }
}

///|
pub fn StudioConfig::seed(
  self : StudioConfig,
  dark : Bool,
  enforce_wcag : Bool,
) -> @ColorsDesign.ThemeSeed {
  {
    accent: self.accent,
    surface: if dark {
      self.dark_surface
    } else {
      self.light_surface
    },
    ink: if dark {
      self.dark_ink
    } else {
      self.light_ink
    },
    contrast: self.contrast,
    is_dark: dark,
    success: self.success,
    warning: self.warning,
    danger: self.danger,
    info: self.info,
    enforce_wcag,
  }
}

///|
pub fn StudioConfig::scheme(
  self : StudioConfig,
  dark : Bool,
  enforce_wcag : Bool,
) -> @ColorsDesign.SurfaceScheme {
  @TailwindTokens.solve_surface_scheme(
    self.seed(dark, enforce_wcag),
    target=self.target,
    surface=self.shape.surface,
  )
}

///|
fn apply_pinned_slots(
  pal : @TailwindTokens.SemanticPalette,
  pinned : Map[String, String],
) -> @TailwindTokens.SemanticPalette {
  let mut cur = pal
  pinned.each(fn(k, hex) {
    match @Colors.Color::parse(hex.trim().to_owned()) {
      Some(c) => {
        let u32 = @TailwindTokens.RgbaColor::from_color(c).to_u32()
        cur = cur.with_slot(k, u32)
      }
      None => ()
    }
  })
  cur
}

///|
fn preview_token_map(
  scheme : @ColorsDesign.SurfaceScheme,
  shape : @TailwindTokens.ThemeShape,
  pinned : Map[String, String],
  cvd_mode : String,
  cvd_severity : Double,
) -> Map[String, UInt32] {
  let m = @TailwindTokens.surface_scheme_to_token_map(scheme)
  @TailwindTokens.surface_edge_tokens(scheme, shape).each(fn(k, v) { m[k] = v })
  let pal = apply_pinned_slots(
    @TailwindTokens.SemanticPalette::from_scheme(scheme),
    pinned,
  )
  m["surface"] = pal.surface
  m["panel"] = pal.panel
  m["raised"] = pal.raised
  m["inactive-accent"] = pal.inactive_accent
  @TailwindTokens.surface_material_tokens(scheme, shape).each(fn(k, v) {
    m[k] = v
  })
  pinned.each(fn(k, hex) {
    match @Colors.Color::parse(hex.trim().to_owned()) {
      Some(c) => {
        let u32 = @TailwindTokens.RgbaColor::from_color(c).to_u32()
        match k {
          "canvas" => {
            m["canvas"] = u32
            m["background"] = u32
            m["surface-under"] = u32
          }
          "surface" => {
            m["surface"] = u32
            m["card"] = u32
            m["popover"] = u32
            m["sidebar"] = u32
          }
          "panel" => {
            m["panel"] = u32
            m["secondary"] = u32
            m["muted"] = u32
          }
          "raised" => {
            m["raised"] = u32
            m["elevated"] = u32
            m["hover"] = u32
          }
          "label" => {
            m["label"] = u32
            m["foreground"] = u32
            m["card-foreground"] = u32
            m["sidebar-foreground"] = u32
          }
          "muted" => {
            m["muted-foreground"] = u32
            m["text-muted"] = u32
          }
          "accent" => {
            m["accent"] = u32
            m["primary"] = u32
            m["ring"] = u32
            m["text-accent"] = u32
          }
          "inactive_accent" | "inactive-accent" => {
            m["inactive-accent"] = u32
            m["inactive_accent"] = u32
          }
          "on_accent" | "on-accent" => {
            m["on_accent"] = u32
            m["on-accent"] = u32
            m["primary-foreground"] = u32
          }
          "border" => {
            m["border"] = u32
            m["input"] = u32
            m["border-soft"] = u32
          }
          "danger" => {
            m["danger"] = u32
            m["destructive"] = u32
          }
          "success" => m["success"] = u32
          _ => m[k] = u32
        }
      }
      None => ()
    }
  })
  if parse_cvd_mode(cvd_mode) is Some(_) && cvd_severity > 0.0 {
    let keys : Array[String] = []
    m.each(fn(k, _v) { keys.push(k) })
    for k in keys {
      let v = m[k]
      let orig = @Colors.Color::from_packed(v)
      if orig.a() > 0 {
        let sim = apply_cvd_color(orig, cvd_mode, cvd_severity)
        m[k] = @TailwindTokens.RgbaColor::from_color(sim).to_u32()
      }
    }
  }
  m
}

///|
fn StudioConfig::extra_patch(
  self : StudioConfig,
) -> @TailwindTokens.DesignTokensPatch {
  {
    ..@TailwindTokens.DesignTokensPatch::empty(),
    radii: Some(self.radius_overrides),
    durations: Some(self.durations),
    springs: Some(self.springs),
    text_scale: Some(
      @TailwindTokens.scaled_text_scale(
        scale=self.type_scale,
        leading=self.type_leading,
      ),
    ),
  }
}

///|
fn StudioConfig::to_design_spec_from(
  self : StudioConfig,
  light_tokens : Map[String, UInt32],
  dark_tokens : Map[String, UInt32],
) -> @TailwindTokens.DesignSystemSpec {
  let name = slugify(self.name)
  let base = @TailwindTokens.default_design_system()
    .extend_spec(name~, tokens_patch={
      ..@TailwindTokens.DesignTokensPatch::empty(),
      light: Some(light_tokens),
      dark: Some(dark_tokens),
    })
    .extend_spec(name~, tokens_patch=self.shape.to_patch())
    .extend_spec(name~, tokens_patch=self.extra_patch())
  @UiKitSkinCore.with_base_parts(base)
}

///|
pub fn StudioConfig::to_design_spec(
  self : StudioConfig,
) -> @TailwindTokens.DesignSystemSpec {
  let light = self.scheme(false, self.enforce_wcag)
  let dark = self.scheme(true, self.enforce_wcag)
  self.to_design_spec_from(
    preview_token_map(
      light,
      self.shape,
      self.pinned_slots,
      self.cvd_mode,
      self.cvd_severity,
    ),
    preview_token_map(
      dark,
      self.shape,
      self.pinned_slots,
      self.cvd_mode,
      self.cvd_severity,
    ),
  )
}

///|
fn StudioConfig::to_semantic_spec_from(
  self : StudioConfig,
  light : @ColorsDesign.SurfaceScheme,
  dark : @ColorsDesign.SurfaceScheme,
) -> @TailwindTokens.DesignSystemSpec {
  let name = slugify(self.name)
  let base = @TailwindTokens.semantic_design_system(
    light_scheme=light,
    dark_scheme=dark,
    light=@TailwindTokens.SemanticPalette::from_scheme(light),
    dark=@TailwindTokens.SemanticPalette::from_scheme(dark),
    name~,
    shape=self.shape,
  ).extend_spec(name~, tokens_patch=self.extra_patch())
  @UiKitSkinCore.with_base_parts(base)
}

///|
pub fn StudioConfig::to_semantic_spec(
  self : StudioConfig,
) -> @TailwindTokens.DesignSystemSpec {
  let light = self.scheme(false, self.enforce_wcag)
  let dark = self.scheme(true, self.enforce_wcag)
  self.to_semantic_spec_from(light, dark)
}

///|
fn build_hue_ramp(
  name : String,
  seed : @Colors.Color,
  bg : @Colors.Color,
) -> HueRamp {
  let seed_rgba = seed.to_rgba()
  let bg_rgba = bg.to_rgba()
  let acc_scale = @ColorsDesign.generate_accessible_scale(
    seed_rgba,
    bg_rgba,
    name~,
  )
  let accessible : Array[SwatchInfo] = Array(capacity=acc_scale.steps.length())
  for step in acc_scale.steps {
    accessible.push(swatch_from_accessible_step(step))
  }
  let naive_colors = @ColorsDesign.hsl_naive_scale(seed_rgba, steps=10)
  let step_names = [
    "50", "100", "200", "300", "400", "500", "600", "700", "800", "900",
  ]
  let naive_hsl : Array[SwatchInfo] = Array(capacity=naive_colors.length())
  for i, col in naive_colors {
    naive_hsl.push(swatch_from_color_with_bg(step_names[i], col, bg_rgba))
  }
  { name, seed_hex: seed.to_hex().to_lower(), accessible, naive_hsl, }
}

///|
fn l_spread(values : Array[Double]) -> Double {
  if values.is_empty() {
    return 0.0
  }
  let mut lo = values[0]
  let mut hi = values[0]
  for v in values {
    if v < lo {
      lo = v
    }
    if v > hi {
      hi = v
    }
  }
  round1(hi - lo)
}

///|
fn fill_info(
  name : String,
  raw : @Colors.Color,
  fill : @Colors.Color,
  on : @Colors.Color,
) -> FillSolverInfo {
  {
    name,
    seed_hex: raw.to_hex().to_lower(),
    fill_hex: fill.to_hex().to_lower(),
    on_hex: on.to_hex().to_lower(),
    wcag: round2(@ColorsDesign.wcag_contrast(on.to_rgba(), fill.to_rgba())),
    apca: round1(
      @ColorsDesign.contrast_apca(text=on.to_rgba(), bg=fill.to_rgba()),
    ),
    adjusted: raw != fill,
    wcag21_picks_black: @ColorsDesign.wcag_contrast(
      @Colors.Color::rgb(r=16, g=16, b=20).to_rgba(),
      raw.to_rgba(),
    ) >
    @ColorsDesign.wcag_contrast(
      @Colors.Color::rgb(r=255, g=255, b=255).to_rgba(),
      raw.to_rgba(),
    ),
  }
}

///|
pub fn compute_snapshot(cfg : StudioConfig) -> StudioSnapshot {
  let light_scheme = cfg.scheme(false, cfg.enforce_wcag)
  let dark_scheme = cfg.scheme(true, cfg.enforce_wcag)
  let scheme = if cfg.is_dark { dark_scheme } else { light_scheme }
  let raw_seed = cfg.seed(cfg.is_dark, cfg.enforce_wcag)
  let active_seed = {
    ..raw_seed,
    surface: scheme.seed.surface,
    ink: scheme.seed.ink,
  }
  let surface = active_seed.surface
  let ink = active_seed.ink
  let light_tokens = preview_token_map(
    light_scheme,
    cfg.shape,
    cfg.pinned_slots,
    cfg.cvd_mode,
    cfg.cvd_severity,
  )
  let dark_tokens = preview_token_map(
    dark_scheme,
    cfg.shape,
    cfg.pinned_slots,
    cfg.cvd_mode,
    cfg.cvd_severity,
  )
  let design = cfg.to_design_spec_from(light_tokens, dark_tokens)
  let semantic_design = cfg.to_semantic_spec_from(light_scheme, dark_scheme)
  // Studio chrome (rail + workspace shell) mirrors the Web page: the edited
  // theme's *colours* on stock Tailwind shape, type and elevation. Only the
  // preview regions carry the full DesignSystemSpec.
  // Same derivation as the Web's `:root` variables (`chromeThemeCss`): a
  // WCAG-guarded plain surface scheme from the active seed, so the tool stays
  // readable whatever the preview style does. It is solved for the active
  // mode only, hence the same map on both sides.
  let chrome_target = match cfg.target {
    @TailwindTokens.ContrastTarget::High => cfg.target
    _ => @TailwindTokens.ContrastTarget::Standard
  }
  let can_reuse_scheme_for_chrome = cfg.enforce_wcag &&
    cfg.target == chrome_target &&
    raw_seed == active_seed &&
    (match cfg.shape.surface {
      @TailwindTokens.SurfaceStyle::Soft
      | @TailwindTokens.SurfaceStyle::Tactile
      | @TailwindTokens.SurfaceStyle::Pixel => true
      _ => false
    })
  let chrome_scheme = if can_reuse_scheme_for_chrome {
    scheme
  } else {
    @TailwindTokens.apply_contrast_target(
      @ColorsDesign.generate_surface_scheme({
        ..active_seed,
        enforce_wcag: true,
      }),
      chrome_target,
    )
  }
  let chrome_tokens = @TailwindTokens.surface_scheme_to_token_map(chrome_scheme)
  let chrome_base = @TailwindTokens.default_design_system()
  let chrome_design = @UiKitSkinCore.with_base_parts(
    @TailwindTokens.DesignSystemSpec::new(
      name="studio-chrome",
      tokens={
        ..chrome_base.tokens,
        light: chrome_tokens,
        dark: chrome_tokens,
      },
      parts=chrome_base.parts,
    ),
  )

  let hues = [
    build_hue_ramp("Accent", active_seed.accent, surface),
    build_hue_ramp("Success", active_seed.success, surface),
    build_hue_ramp("Warning", active_seed.warning, surface),
    build_hue_ramp("Danger", active_seed.danger, surface),
    build_hue_ramp("Info", active_seed.info, surface),
    build_hue_ramp("Neutral", ink, surface),
  ]

  let step500_pairs : Array[Step500Pair] = []
  let oklch_ls : Array[Double] = []
  let hsl_ls : Array[Double] = []
  for h in hues {
    if h.accessible.length() > 5 && h.naive_hsl.length() > 5 {
      let ok500 = h.accessible[5]
      let hsl500 = h.naive_hsl[5]
      step500_pairs.push({ name: h.name, naive: hsl500, oklch: ok500, })
      oklch_ls.push(ok500.lab_l)
      hsl_ls.push(hsl500.lab_l)
    }
  }

  let pal = apply_pinned_slots(
    @TailwindTokens.SemanticPalette::from_scheme(scheme),
    cfg.pinned_slots,
  )
  let semantic_slots : Array[(String, String, String)] = []
  for pair in pal.slots() {
    let col = @Colors.Color::from_packed(pair.1)
    semantic_slots.push(
      (pair.0, col.to_hex().to_lower(), contrast_text_hex(col)),
    )
  }

  let fills : Array[FillSolverInfo] = [
    fill_info("Accent", scheme.seed.accent, scheme.accent, scheme.on_accent),
    fill_info("Success", scheme.seed.success, scheme.success, scheme.on_success),
    fill_info("Warning", scheme.seed.warning, scheme.warning, scheme.on_warning),
    fill_info("Danger", scheme.seed.danger, scheme.danger, scheme.on_danger),
    fill_info("Info", scheme.seed.info, scheme.info, scheme.on_info),
  ]

  let accent_steps = hues[0].accessible
  let step_rgbas : Array[@Colors.Rgba] = Array(capacity=accent_steps.length())
  for s in accent_steps {
    step_rgbas.push(parse_hex_or(s.hex, surface).to_rgba())
  }
  let accent_matrix : Array[Array[(Double, Double)]] = Array(
    capacity=step_rgbas.length(),
  )
  for r in 0..<step_rgbas.length() {
    let fg_col = step_rgbas[r]
    let row : Array[(Double, Double)] = Array(capacity=step_rgbas.length())
    for c in 0..<step_rgbas.length() {
      let bg_col = step_rgbas[c]
      row.push(
        (
          round2(@ColorsDesign.wcag_contrast(fg_col, bg_col)),
          round1(@ColorsDesign.contrast_apca(text=fg_col, bg=bg_col)),
        ),
      )
    }
    accent_matrix.push(row)
  }

  let active_tokens = if cfg.is_dark { dark_tokens } else { light_tokens }
  let token_keys : Array[String] = []
  active_tokens.each(fn(k, _v) { token_keys.push(k) })
  token_keys.sort()
  let token_entries : Array[(String, String, String, Double)] = []
  let surf_rgba = surface.to_rgba()
  for k in token_keys {
    let col = @Colors.Color::from_packed(active_tokens[k])
    if col.a() > 0 {
      let w = round2(@ColorsDesign.wcag_contrast(col.to_rgba(), surf_rgba))
      token_entries.push(
        (k, col.to_hex().to_lower(), contrast_text_hex(col), w),
      )
    }
  }
  let audits : Array[AuditRow] = []
  let mut passed_count : Int32 = 0
  let audit_list = @TailwindTokens.audit_for_target(scheme, cfg.target)
  for e in audit_list {
    if e.passed {
      passed_count += 1
    }
    audits.push({
      pair: e.pair,
      fg_hex: e.fg.to_hex().to_lower(),
      bg_hex: e.bg.to_hex().to_lower(),
      wcag: round2(e.wcag),
      apca: round1(e.apca),
      level: level_str(e.level),
      required: round2(e.required),
      passed: e.passed,
    })
  }

  {
    config: cfg,
    design,
    semantic_design,
    chrome_design,
    surface_hex: surface.to_hex().to_lower(),
    ink_hex: ink.to_hex().to_lower(),
    hues,
    step500_pairs,
    oklch_l_spread: l_spread(oklch_ls),
    hsl_l_spread: l_spread(hsl_ls),
    semantic_slots,
    fills,
    accent_matrix,
    token_entries,
    token_count: active_tokens.length(),
    audits,
    audit_passed: passed_count,
    audit_total: audit_list.length(),
  }
}

///|
pub fn config_from_recipe(r : @TailwindTokens.StyleRecipe) -> StudioConfig {
  {
    name: r.name,
    preset_id: r.id,
    accent: r.light_seed.accent,
    success: r.light_seed.success,
    warning: r.light_seed.warning,
    danger: r.light_seed.danger,
    info: r.light_seed.info,
    light_surface: r.light_seed.surface,
    light_ink: r.light_seed.ink,
    dark_surface: r.dark_seed.surface,
    dark_ink: r.dark_seed.ink,
    contrast: r.light_seed.contrast,
    is_dark: r.prefers_dark,
    enforce_wcag: r.light_seed.enforce_wcag,
    target: r.target,
    shape: r.shape,
    radius_overrides: r.radii,
    durations: r.durations,
    springs: r.springs,
    type_scale: r.type_scale,
    type_leading: r.type_leading,
    pinned_slots: Map([]),
    cvd_mode: "none",
    cvd_severity: 1.0,
  }
}

///|
pub fn config_from_holt_family(
  family : @TailwindTokens.SemanticFamily,
  dark~ : Bool = false,
) -> StudioConfig {
  let lpal = @TailwindTokens.semantic_family_palette(family, dark=false)
  let dpal = @TailwindTokens.semantic_family_palette(family, dark=true)
  let base = config_from_recipe(@TailwindTokens.cupertino_glass_recipe())
  let name = match family {
    Apple => "Apple"
    Neutral => "Neutral"
    Synth => "Synth"
    Terminal => "Terminal"
  }
  let shape : @TailwindTokens.ThemeShape = {
    ..base.shape,
    corner_curve: family.corner_curve(),
    surface: match family {
      Apple => @TailwindTokens.SurfaceStyle::Glass
      Neutral => @TailwindTokens.SurfaceStyle::Soft
      Synth => @TailwindTokens.SurfaceStyle::Tactile
      Terminal => @TailwindTokens.SurfaceStyle::Pixel
    },
  }
  {
    ..base,
    name: "HOLT " + name,
    preset_id: "holt-" + family.name(),
    accent: @Colors.Color::from_packed(lpal.accent),
    success: @Colors.Color::from_packed(lpal.success),
    danger: @Colors.Color::from_packed(lpal.danger),
    light_surface: @Colors.Color::from_packed(lpal.canvas),
    light_ink: @Colors.Color::from_packed(lpal.label),
    dark_surface: @Colors.Color::from_packed(dpal.canvas),
    dark_ink: @Colors.Color::from_packed(dpal.label),
    is_dark: dark || lpal == dpal,
    shape,
  }
}

///|
fn recipe_display_label(id : String, fallback : String) -> String {
  match id {
    "joyful-tactile" => "Cartridge"
    "vaporwave-pixel" => "Tokyo 90s"
    "material-tonal" => "Material 3"
    "cupertino-glass" => "Apple HIG"
    "fluent-mica" => "WinUI 3"
    _ => fallback
  }
}

///|
fn config_swatches(cfg : StudioConfig) -> Array[String] {
  [
    cfg.accent.to_hex().to_lower(),
    cfg.info.to_hex().to_lower(),
    cfg.success.to_hex().to_lower(),
    cfg.warning.to_hex().to_lower(),
    cfg.danger.to_hex().to_lower(),
  ]
}

///|
pub fn builtin_presets() -> Array[StudioPreset] {
  let out : Array[StudioPreset] = []
  for r in @TailwindTokens.style_recipes() {
    let cfg = config_from_recipe(r)
    out.push({
      id: r.id,
      category: "Signature Styles",
      name: recipe_display_label(r.id, r.name),
      tagline: "\{r.name} · \{r.shape.surface.name()} · \{r.shape.texture.name()}",
      accent_hex: cfg.accent.to_hex().to_lower(),
      surface_hex: cfg.light_surface.to_hex().to_lower(),
      swatches: config_swatches(cfg),
      config: cfg,
    })
  }
  for
    family in [
      @TailwindTokens.SemanticFamily::Apple,
      @TailwindTokens.SemanticFamily::Neutral,
      @TailwindTokens.SemanticFamily::Synth,
      @TailwindTokens.SemanticFamily::Terminal,
    ] {
    let cfg = config_from_holt_family(family)
    let short_name = match family {
      Apple => "Apple"
      Neutral => "Neutral"
      Synth => "Synth"
      Terminal => "Terminal"
    }
    out.push({
      id: cfg.preset_id,
      category: "HOLT Families",
      name: short_name,
      tagline: family.corner_curve().name(),
      accent_hex: cfg.accent.to_hex().to_lower(),
      surface_hex: cfg.light_surface.to_hex().to_lower(),
      swatches: [
        cfg.accent.to_hex().to_lower(),
        cfg.light_surface.to_hex().to_lower(),
        cfg.dark_surface.to_hex().to_lower(),
      ],
      config: cfg,
    })
  }
  let base_stripe = {
    ..config_from_recipe(@TailwindTokens.material_tonal_recipe()),
    name: "Stripe Indigo",
    preset_id: "stripe-indigo",
    accent: parse_hex_or("#635bff", @Colors.Color::rgb(r=99, g=91, b=255)),
    light_surface: parse_hex_or(
      "#ffffff",
      @Colors.Color::rgb(r=255, g=255, b=255),
    ),
    light_ink: parse_hex_or("#0a2540", @Colors.Color::rgb(r=10, g=37, b=64)),
    shape: @TailwindTokens.ThemeShape::new(
      surface=@TailwindTokens.SurfaceStyle::Soft,
    ),
    radius_overrides: Map([]),
  }
  let base_stripe_night = {
    ..base_stripe,
    name: "Stripe Night",
    preset_id: "stripe-night",
    is_dark: true,
  }
  let base_codex = {
    ..base_stripe,
    name: "Codex Slate",
    preset_id: "codex-slate",
    accent: parse_hex_or("#0969da", @Colors.Color::rgb(r=9, g=105, b=218)),
    light_surface: parse_hex_or(
      "#f6f8fa",
      @Colors.Color::rgb(r=246, g=248, b=250),
    ),
    light_ink: parse_hex_or("#1f2328", @Colors.Color::rgb(r=31, g=35, b=40)),
  }
  let base_emerald = {
    ..base_stripe,
    name: "Emerald Paper",
    preset_id: "emerald-paper",
    accent: parse_hex_or("#059669", @Colors.Color::rgb(r=5, g=150, b=105)),
    light_surface: parse_hex_or(
      "#fafaf7",
      @Colors.Color::rgb(r=250, g=250, b=247),
    ),
  }
  let base_codex_green = {
    ..base_stripe,
    name: "Codex Green",
    preset_id: "codex-green",
    accent: parse_hex_or("#1f883d", @Colors.Color::rgb(r=31, g=136, b=61)),
    light_surface: parse_hex_or(
      "#f6f8fa",
      @Colors.Color::rgb(r=246, g=248, b=250),
    ),
    light_ink: parse_hex_or("#1f2328", @Colors.Color::rgb(r=31, g=35, b=40)),
  }
  let base_rose_obsidian = {
    ..base_stripe,
    name: "Rose Obsidian",
    preset_id: "rose-obsidian",
    accent: parse_hex_or("#e11d48", @Colors.Color::rgb(r=225, g=29, b=72)),
    dark_surface: parse_hex_or("#120e12", @Colors.Color::rgb(r=18, g=14, b=18)),
    dark_ink: parse_hex_or("#faf5f7", @Colors.Color::rgb(r=250, g=245, b=247)),
    is_dark: true,
  }
  let base_amber_brutalist = {
    ..base_stripe,
    name: "Amber Brutalist",
    preset_id: "amber-brutalist",
    accent: parse_hex_or("#d97706", @Colors.Color::rgb(r=217, g=119, b=6)),
    light_surface: parse_hex_or(
      "#fffdf5",
      @Colors.Color::rgb(r=255, g=253, b=245),
    ),
    light_ink: parse_hex_or("#1c1917", @Colors.Color::rgb(r=28, g=25, b=23)),
    shape: @TailwindTokens.ThemeShape::new(
      radius_style=@TailwindTokens.RadiusStyle::Sharp,
      border_width=2.0,
      surface=@TailwindTokens.SurfaceStyle::Tactile,
    ),
  }
  for
    pair in [
      (base_stripe, "WCAG + APCA"),
      (base_stripe_night, "Dark Slate"),
      (base_codex, "Desktop"),
      (base_codex_green, "GitHub"),
      (base_emerald, "Editorial"),
      (base_rose_obsidian, "Velvet Dark"),
      (base_amber_brutalist, "2px Ink"),
    ] {
    let cfg = pair.0
    out.push({
      id: cfg.preset_id,
      category: "Studio Presets",
      name: cfg.name,
      tagline: pair.1,
      accent_hex: cfg.accent.to_hex().to_lower(),
      surface_hex: cfg.light_surface.to_hex().to_lower(),
      swatches: [cfg.accent.to_hex().to_lower()],
      config: cfg,
    })
  }
  out
}

///|
pub fn find_preset_config(id : String) -> StudioConfig? {
  for p in builtin_presets() {
    if p.id == id {
      return Some(p.config)
    }
  }
  None
}

///|
pub fn default_config() -> StudioConfig {
  find_preset_config("material-tonal").unwrap_or_else(fn() {
    config_from_recipe(@TailwindTokens.material_tonal_recipe())
  })
}
