///|
/// Platform-neutral `UiCanvas` (`HDB1`) 2D vector chart renderers & incremental
/// session sync for Design System Studio (`native+js`, zero FFI).
///
/// Replaces hundreds of fake-SVG dot/rotated-bar `NSView`/DOM nodes across:
/// - Scales Section 1: Naive HSL & OKLCH perceptual lightness ramp charts
/// - Gallery Motion & Spring Lab: step response curve
/// - Gallery Cards: audit pass-rate sparkline + area fill
/// - Sidebar Motion panel: mini spring response curve

///|
pub const RAMP_CHART_HSL_TESTID : String = "ramp-chart-hsl"

///|
pub const RAMP_CHART_OKLCH_TESTID : String = "ramp-chart-oklch"

///|
pub const GALLERY_SPRING_CANVAS_TESTID : String = "gallery-spring-canvas"

///|
pub const GALLERY_SPARK_CANVAS_TESTID : String = "gallery-spark-canvas"

///|
pub const SIDEBAR_SPRING_CANVAS_TESTID : String = "sidebar-spring-canvas"

///|
fn canvas_u32_rgba(c : UInt32) -> (Double, Double, Double, Double) {
  let r = ((c >> 24) & 0xFFU).reinterpret_as_int().to_double() / 255.0
  let g = ((c >> 16) & 0xFFU).reinterpret_as_int().to_double() / 255.0
  let b = ((c >> 8) & 0xFFU).reinterpret_as_int().to_double() / 255.0
  let a = (c & 0xFFU).reinterpret_as_int().to_double() / 255.0
  (r, g, b, a)
}

///|
fn canvas_hex_rgba(hex : String) -> (Double, Double, Double, Double) {
  let (r255, g255, b255, a) = sc_hex_rgb(hex)
  (r255 / 255.0, g255 / 255.0, b255 / 255.0, a)
}

///|
fn canvas_token_rgba(
  ds : @TailwindTokens.DesignSystemSpec,
  name : String,
  dark : Bool,
  fallback : (Double, Double, Double, Double),
) -> (Double, Double, Double, Double) {
  match ds.resolve_color(name[:], dark~) {
    Some(u32) => canvas_u32_rgba(u32)
    None => fallback
  }
}

///|
fn canvas_draw_dashed_hline(
  b : @UiCanvas.DrawBatchBuilder,
  x0 : Double,
  x1 : Double,
  y : Double,
  lw : Double,
  dash : Double,
  gap : Double,
  r : Double,
  g : Double,
  bl : Double,
  a : Double,
) -> Unit {
  let stride = (dash + gap).max(1.0)
  let mut x = x0
  while x < x1 {
    let seg_end = (x + dash).min(x1)
    if seg_end > x {
      b.draw_line(x, y, seg_end, y, lw, r, g, bl, a~)
    }
    x = x + stride
  }
}

///|
fn canvas_draw_polyline(
  b : @UiCanvas.DrawBatchBuilder,
  xs : Array[Double],
  ys : Array[Double],
  lw : Double,
  r : Double,
  g : Double,
  bl : Double,
  a : Double,
) -> Unit {
  let n = xs.length().min(ys.length())
  if n < 2 {
    return
  }
  let join_r = (lw * 0.5).max(0.5)
  for i in 0..<(n - 1) {
    b.draw_line(xs[i], ys[i], xs[i + 1], ys[i + 1], lw, r, g, bl, a~)
    if i > 0 {
      b.fill_circle(xs[i], ys[i], join_r, r, g, bl, a~)
    }
  }
}

///|
/// Build an `HDB1` draw batch for Scales Section 1 ramp chart (`use_oklch = false` for Naive HSL, `true` for OKLCH).
pub fn build_ramp_chart_batch(
  hues : Array[@StudioCore.HueRamp],
  hidden : Map[String, Bool],
  use_oklch : Bool,
  chart_w : Double,
  fg_rgba : (Double, Double, Double, Double),
) -> Bytes {
  let s = (chart_w / 460.0).min(1.0).max(0.25)
  let oy = (220.0 - 220.0 * s) / 2.0
  let pad_l = 34.0
  let pad_t = 14.0
  let plot_w = 460.0 - 34.0 - 14.0
  let plot_h = 220.0 - 14.0 - 28.0
  let (fr, fg, fb, fa) = fg_rgba
  let grid_lw = s.max(1.0)
  let b = @UiCanvas.DrawBatchBuilder::new(capacity=8192)

  // Horizontal grid lines (solid at 0/25/75/100, dashed at 50)
  let gx0 = pad_l * s
  let gx1 = (pad_l + plot_w) * s
  for yv in [0.0, 25.0, 50.0, 75.0, 100.0] {
    let y = oy + (pad_t + plot_h * (1.0 - yv / 100.0)) * s
    if yv == 50.0 {
      canvas_draw_dashed_hline(
        b,
        gx0,
        gx1,
        y,
        grid_lw,
        4.0 * s,
        3.0 * s,
        fr,
        fg,
        fb,
        fa * 0.3,
      )
    } else {
      b.draw_line(gx0, y, gx1, y, grid_lw, fr, fg, fb, a=fa * 0.12)
    }
  }

  // Hue polylines + filled/stroked step point markers
  let stroke = (2.2 * s).max(1.2)
  let rad = 3.6 * s
  let ring_lw = (1.2 * s).max(0.9)
  for h in hues {
    if hidden.get(h.name).unwrap_or(false) {
      continue
    }
    let list = if use_oklch { h.accessible } else { h.naive_hsl }
    let n = list.length()
    if n < 2 {
      continue
    }
    let xs : Array[Double] = Array(capacity=n)
    let ys : Array[Double] = Array(capacity=n)
    for i in 0..<n {
      xs.push((pad_l + plot_w * i.to_double() / (n - 1).to_double()) * s)
      ys.push(oy + (pad_t + plot_h * (1.0 - list[i].lab_l / 100.0)) * s)
    }
    let (sr, sg, sb, sa) = canvas_hex_rgba(h.seed_hex)
    canvas_draw_polyline(b, xs, ys, stroke, sr, sg, sb, sa)
    for i in 0..<n {
      let (lr, lg, lb, la) = canvas_hex_rgba(list[i].hex)
      b.fill_circle(xs[i], ys[i], rad, lr, lg, lb, a=la)
      b.stroke_circle(xs[i], ys[i], rad, ring_lw, sr, sg, sb, a=sa)
    }
  }
  b.to_bytes()
}

///|
/// Build an `HDB1` draw batch for Gallery Motion & Spring Lab step response curve.
pub fn build_gallery_spring_batch(
  stiffness : Double,
  damping : Double,
  mass : Double,
  cw : Double,
  ch : Double,
  primary_rgba : (Double, Double, Double, Double),
  fg_rgba : (Double, Double, Double, Double),
) -> Bytes {
  let vw = 480.0
  let vh = 220.0
  let pad = 18.0
  let easing = @UiNative.Easing::Spring(stiffness~, damping~, mass~)
  let samples : Array[Double] = Array(capacity=61)
  let mut hi = 1.2
  let mut lo = 0.0
  for i = 0; i <= 60; i = i + 1 {
    let v = easing.eval(i.to_double() / 60.0)
    if v > hi {
      hi = v
    }
    if v < lo {
      lo = v
    }
    samples.push(v)
  }
  hi = hi + 0.05
  lo = lo - 0.03
  let sx_scale = cw / vw
  let sy_scale = ch / vh
  let x_of = fn(i : Int32) -> Double {
    (pad + (vw - 2.0 * pad) * i.to_double() / 60.0) * sx_scale
  }
  let y_of = fn(v : Double) -> Double {
    (vh - pad - (vh - 2.0 * pad) * (v - lo) / (hi - lo)) * sy_scale
  }
  let (fr, fg, fb, fa) = fg_rgba
  let (pr, pg, pb, pa) = primary_rgba
  let b = @UiCanvas.DrawBatchBuilder::new(capacity=4096)

  let lx = pad * sx_scale
  let rx = (vw - pad) * sx_scale
  b.draw_line(lx, y_of(0.0), rx, y_of(0.0), 1.0, fr, fg, fb, a=fa * 0.15)
  canvas_draw_dashed_hline(
    b,
    lx,
    rx,
    y_of(1.0),
    1.0,
    4.0,
    3.0,
    fr,
    fg,
    fb,
    fa * 0.4,
  )

  let xs : Array[Double] = Array(capacity=samples.length())
  let ys : Array[Double] = Array(capacity=samples.length())
  for i in 0..<samples.length() {
    xs.push(x_of(i))
    ys.push(y_of(samples[i]))
  }
  canvas_draw_polyline(b, xs, ys, 2.0, pr, pg, pb, pa)
  b.to_bytes()
}

///|
/// Build an `HDB1` draw batch for Gallery Cards audit pass-rate sparkline + area fill.
pub fn build_gallery_spark_batch(
  cw : Double,
  ch : Double,
  primary_rgba : (Double, Double, Double, Double),
) -> Bytes {
  let trend : Array[(Double, Double)] = [
    (2.0, 50.0),
    (26.0, 44.0),
    (50.0, 47.0),
    (74.0, 34.0),
    (98.0, 38.0),
    (122.0, 26.0),
    (146.0, 30.0),
    (170.0, 18.0),
    (194.0, 22.0),
    (218.0, 10.0),
    (238.0, 12.0),
  ]
  let sx = cw / 240.0
  let sy = ch / 64.0
  let (pr, pg, pb, pa) = primary_rgba
  let b = @UiCanvas.DrawBatchBuilder::new(capacity=4096)

  // 12% opacity area fill beneath the trend polyline
  for i = 0; i + 1 < trend.length(); i = i + 1 {
    let (x0, y0) = trend[i]
    let (x1, y1) = trend[i + 1]
    let cols = ((x1 - x0) / 2.0).ceil().to_int().max(1)
    let step_x = (x1 - x0) / cols.to_double()
    for j in 0..<cols {
      let t = (j.to_double() + 0.5) / cols.to_double()
      let rx = (x0 + step_x * j.to_double()) * sx
      let rw = (step_x * sx).max(1.0)
      let ry = (y0 + (y1 - y0) * t) * sy
      let rh = (ch - ry).max(0.0)
      if rh > 0.0 {
        b.fill_rect(rx, ry, rw, rh, pr, pg, pb, a=pa * 0.12)
      }
    }
  }

  let xs : Array[Double] = Array(capacity=trend.length())
  let ys : Array[Double] = Array(capacity=trend.length())
  for pt in trend {
    xs.push(pt.0 * sx)
    ys.push(pt.1 * sy)
  }
  canvas_draw_polyline(b, xs, ys, 2.2, pr, pg, pb, pa)
  b.to_bytes()
}

///|
/// Build an `HDB1` draw batch for Sidebar Motion panel mini spring response plot.
pub fn build_sidebar_spring_batch(
  k : Double,
  d : Double,
  mass : Double,
  cw : Double,
  ch : Double,
  primary_rgba : (Double, Double, Double, Double),
  fg_rgba : (Double, Double, Double, Double),
) -> Bytes {
  let settle = sb_spring_settle_ms(k, d, mass)
  let n = 120
  let raw_ys : Array[Double] = Array(capacity=n)
  let mut hi = 1.2
  let mut lo = 0.0
  for i in 0..<n {
    let t = settle.to_double() / 1000.0 * i.to_double() / (n - 1).to_double()
    let y = sb_spring_at(k, d, mass, t)
    hi = hi.max(y)
    lo = lo.min(y)
    raw_ys.push(y)
  }
  hi = hi + 0.05
  lo = lo - 0.03
  let sc = cw / 300.0
  let oy = (ch - 96.0 * sc) / 2.0
  let pad_x = cw * 0.04
  let span_x = cw - 2.0 * pad_x
  let py = fn(v : Double) -> Double {
    oy + (96.0 - 12.0 - 72.0 * (v - lo) / (hi - lo)) * sc
  }
  let (fr, fg, fb, fa) = fg_rgba
  let (pr, pg, pb, pa) = primary_rgba
  let b = @UiCanvas.DrawBatchBuilder::new(capacity=6144)

  b.draw_line(pad_x, py(0.0), cw - pad_x, py(0.0), 1.0, fr, fg, fb, a=fa * 0.15)
  canvas_draw_dashed_hline(
    b,
    pad_x,
    cw - pad_x,
    py(1.0),
    1.0,
    4.0,
    3.0,
    fr,
    fg,
    fb,
    fa * 0.4,
  )

  let xs : Array[Double] = Array(capacity=n)
  let ys : Array[Double] = Array(capacity=n)
  for i in 0..<n {
    xs.push(pad_x + span_x * i.to_double() / (n - 1).to_double())
    ys.push(py(raw_ys[i]))
  }
  canvas_draw_polyline(b, xs, ys, 2.2, pr, pg, pb, pa)
  b.to_bytes()
}

///|
/// Per-canvas incremental cache so unchanged charts skip `HDB1` encoding and repaints.
pub struct CanvasSyncCache {
  priv entries : Map[String, String]
  priv mut syncing : Bool
  priv mut synced_ok : Bool
  priv mut last_snap : @StudioCore.StudioSnapshot?
  priv mut last_hidden_hues : Map[String, Bool]?
  priv mut last_tab : StudioTab?
  priv mut last_spring_name : String
  priv mut last_springs : Map[String, (Double, Double, Double)]?
  priv mut last_motion_open : Bool
  priv mut last_chart_w : Double
  priv mut last_viewport_w : Double
  priv mut last_dark : Bool
}

///|
pub fn CanvasSyncCache::new() -> CanvasSyncCache {
  {
    entries: Map([]),
    syncing: false,
    synced_ok: false,
    last_snap: None,
    last_hidden_hues: None,
    last_tab: None,
    last_spring_name: "",
    last_springs: None,
    last_motion_open: false,
    last_chart_w: -1.0,
    last_viewport_w: -1.0,
    last_dark: false,
  }
}

///|
fn canvas_hidden_sig(hidden : Map[String, Bool]) -> String {
  if hidden.is_empty() {
    return ""
  }
  let parts : Array[String] = []
  for k, v in hidden {
    if v {
      parts.push(k)
    }
  }
  parts.sort()
  parts.join(",")
}

///|
fn canvas_hues_sig(
  hues : Array[@StudioCore.HueRamp],
  use_oklch : Bool,
) -> String {
  let sb = StringBuilder(capacity=256)
  for h in hues {
    sb.write_string(h.name)
    sb.write_char('=')
    sb.write_string(h.seed_hex)
    sb.write_char(':')
    let list = if use_oklch { h.accessible } else { h.naive_hsl }
    for sw in list {
      sb.write_string(sw.hex)
      sb.write_char(',')
      sb.write_string(sw.lab_l.round().to_int().to_string())
      sb.write_char(';')
    }
  }
  sb.to_string()
}

///|
fn[Node] push_canvas_if_changed(
  session : @UiHost.UiHostSession[Node],
  cache : CanvasSyncCache,
  testid : String,
  fallback_w : Double,
  fallback_h : Double,
  sig_extra : String,
  build : (Double, Double) -> Bytes,
) -> Bool {
  guard session.find_node_by_testid(testid) is Some(id) else { return false }
  guard session.get_node(id) is Some(live) && !live.disposed else {
    return false
  }
  let (w, h, need_fallback_props) = match live.last_frame {
    Some(r) if r.w > 0.0 && r.h > 0.0 => (r.w, r.h, false)
    _ => (fallback_w, fallback_h, true)
  }
  let cache_key = "\{id}|\{w.round().to_int()}x\{h.round().to_int()}|\{sig_extra}"
  if cache.entries.get(testid) == Some(cache_key) {
    return true
  }
  if need_fallback_props {
    session.set_raw_prop(id, "width", Num(w))
    session.set_raw_prop(id, "height", Num(h))
  }
  let bytes = build(w, h)
  match session.run_op("set_batch", target_id=id, arg=Bytes(bytes)) {
    Ok(_) => {
      cache.entries[testid] = cache_key
      true
    }
    Err(_) => false
  }
}

///|
/// Synchronize mounted active `UiCanvas` (`HDB1`) chart views in `session` with `model`.
/// Short-circuits in O(1) when snapshot/tab/section/size inputs are physically unchanged
/// and only syncs canvases visible in the active tab or expanded Motion accordion.
pub fn[Node] sync_studio_canvases(
  session : @UiHost.UiHostSession[Node],
  model : StudioModel,
  cache : CanvasSyncCache,
) -> Unit {
  if cache.syncing {
    return
  }
  let dark = model.config.is_dark
  let snap = model.snapshot
  let tab = model.active_tab
  let motion_open = model.open_sections.get("motion").unwrap_or(false)
  let active_sp = active_spring_name(model)
  let chart_w = if tab == Scales { scales_chart_width(model) } else { 0.0 }
  let snap_same = match cache.last_snap {
    Some(prev) => physical_equal(prev, snap)
    None => false
  }
  let hidden_same = match cache.last_hidden_hues {
    Some(prev) => physical_equal(prev, model.chart_hidden_hues)
    None => false
  }
  let springs_same = match cache.last_springs {
    Some(prev) => physical_equal(prev, model.config.springs)
    None => false
  }
  let size_same = match tab {
    Scales =>
      cache.last_chart_w == chart_w &&
      (
        !motion_open ||
        (cache.last_viewport_w < 900.0) == (model.viewport_w < 900.0)
      )
    Gallery => (cache.last_viewport_w < 900.0) == (model.viewport_w < 900.0)
    Showcase =>
      !motion_open ||
      (cache.last_viewport_w < 900.0) == (model.viewport_w < 900.0)
  }
  if cache.synced_ok &&
    snap_same &&
    hidden_same &&
    cache.last_tab == Some(tab) &&
    cache.last_spring_name == active_sp &&
    springs_same &&
    cache.last_motion_open == motion_open &&
    cache.last_dark == dark &&
    size_same {
    return
  }
  cache.syncing = true
  let chrome_fg = canvas_token_rgba(
    snap.chrome_design,
    "foreground",
    dark,
    if dark {
      (0.94, 0.94, 0.96, 1.0)
    } else {
      (0.09, 0.09, 0.11, 1.0)
    },
  )
  let chrome_primary = canvas_token_rgba(
    snap.chrome_design,
    "primary",
    dark,
    (0.23, 0.51, 0.96, 1.0),
  )
  let mut all_ok = true
  match tab {
    Scales => {
      let s = (chart_w / 460.0).min(1.0).max(0.25)
      let ramp_w = 460.0 * s
      let hidden_sig = canvas_hidden_sig(model.chart_hidden_hues)
      let hsl_sig = "\{canvas_hues_sig(snap.hues, false)}|\{chrome_fg.0}|\{chrome_fg.1}|\{chrome_fg.2}|\{hidden_sig}|\{chart_w.round().to_int()}"
      let oklch_sig = "\{canvas_hues_sig(snap.hues, true)}|\{chrome_fg.0}|\{chrome_fg.1}|\{chrome_fg.2}|\{hidden_sig}|\{chart_w.round().to_int()}"
      let ok1 = push_canvas_if_changed(
        session,
        cache,
        RAMP_CHART_HSL_TESTID,
        ramp_w,
        220.0,
        hsl_sig,
        fn(_w, _h) {
          build_ramp_chart_batch(
            snap.hues,
            model.chart_hidden_hues,
            false,
            chart_w,
            chrome_fg,
          )
        },
      )
      let ok2 = push_canvas_if_changed(
        session,
        cache,
        RAMP_CHART_OKLCH_TESTID,
        ramp_w,
        220.0,
        oklch_sig,
        fn(_w, _h) {
          build_ramp_chart_batch(
            snap.hues,
            model.chart_hidden_hues,
            true,
            chart_w,
            chrome_fg,
          )
        },
      )
      all_ok = ok1 && ok2
    }
    Gallery => {
      let preview_fg = canvas_token_rgba(
        snap.design,
        "foreground",
        dark,
        chrome_fg,
      )
      let preview_primary = canvas_token_rgba(
        snap.design,
        "primary",
        dark,
        chrome_primary,
      )
      let (g_k, g_d, g_m) = snap.design.tokens.springs
        .get("bouncy")
        .unwrap_or((223.8, 16.5, 1.0))
      let gal_spring_sig = "\{g_k}|\{g_d}|\{g_m}|\{preview_primary.0}|\{preview_primary.1}|\{preview_primary.2}|\{preview_fg.0}|\{preview_fg.1}|\{preview_fg.2}|\{dark}"
      let ok1 = push_canvas_if_changed(
        session,
        cache,
        GALLERY_SPRING_CANVAS_TESTID,
        480.0,
        220.0,
        gal_spring_sig,
        fn(w, h) {
          build_gallery_spring_batch(
            g_k, g_d, g_m, w, h, preview_primary, preview_fg,
          )
        },
      )
      let gal_spark_sig = "\{preview_primary.0}|\{preview_primary.1}|\{preview_primary.2}|\{dark}"
      let ok2 = push_canvas_if_changed(
        session,
        cache,
        GALLERY_SPARK_CANVAS_TESTID,
        240.0,
        64.0,
        gal_spark_sig,
        fn(w, h) { build_gallery_spark_batch(w, h, preview_primary) },
      )
      all_ok = ok1 && ok2
    }
    Showcase => ()
  }
  if motion_open {
    let (sp_k, sp_d, sp_m) = match model.config.springs.get(active_sp) {
      Some(sp) => sp
      None => model.config.springs.get("snappy").unwrap_or((320.0, 28.0, 0.9))
    }
    let sb_spring_sig = "\{sp_k}|\{sp_d}|\{sp_m}|\{chrome_primary.0}|\{chrome_primary.1}|\{chrome_primary.2}|\{chrome_fg.0}|\{chrome_fg.1}|\{chrome_fg.2}|\{dark}"
    let ok_sb = push_canvas_if_changed(
      session,
      cache,
      SIDEBAR_SPRING_CANVAS_TESTID,
      289.0,
      96.0,
      sb_spring_sig,
      fn(w, h) {
        build_sidebar_spring_batch(
          sp_k, sp_d, sp_m, w, h, chrome_primary, chrome_fg,
        )
      },
    )
    all_ok = all_ok && ok_sb
  }
  cache.synced_ok = all_ok
  cache.last_snap = Some(snap)
  cache.last_hidden_hues = Some(model.chart_hidden_hues)
  cache.last_tab = Some(tab)
  cache.last_spring_name = active_sp
  cache.last_springs = Some(model.config.springs)
  cache.last_motion_open = motion_open
  cache.last_chart_w = chart_w
  cache.last_viewport_w = model.viewport_w
  cache.last_dark = dark
  cache.syncing = false
}
