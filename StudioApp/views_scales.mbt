///|
/// Tab 1 (`Color System & Scales`): 1:1 port of `ColorStudio/index.html`
/// `#view-system` (lines 431-643 + the JS-rendered parts):
/// 1. Perceptual Lightness: Naive HSL vs OKLCH step-500 strips + L* ramp charts
/// 2. Multi-Hue Accessible Palette (50–900) (+ native inline Swatch Inspector)
/// 3. Accent 10×10 Pairing Matrix (WCAG / APCA)
/// 4. Live Component Preview mini-workspace
/// 5. Searchable Semantic Tokens grid
/// 6. Semantic Foreground / Background Audit
/// 7. Export, Share & Import

///|
/// JS `Number.toFixed(digits)` equivalent.
fn sc_fixed(v : Double, digits : Int32) -> String {
  js_to_fixed(v, digits)
}

///|
/// JS default number-to-string for the small values used here (`7`, `4.5`).
fn sc_num(v : Double) -> String {
  if v == v.round() {
    v.to_int().to_string()
  } else {
    v.to_string()
  }
}

///|
/// Arbitrary-value pixel literal with two decimals (`left-[12.34px]`).
fn sc_px(v : Double) -> String {
  sc_fixed(v, 2) + "px"
}

///|
/// JS `fmtBytes`.
fn sc_fmt_bytes(text : String) -> String {
  let mut n = 0
  for ch in text {
    let c = ch.to_int()
    n = n +
      (if c < 0x80 {
        1
      } else if c < 0x800 {
        2
      } else if c < 0x10000 {
        3
      } else {
        4
      })
  }
  if n < 1024 {
    "\{n} B"
  } else {
    sc_fixed(n.to_double() / 1024.0, 1) + " KB"
  }
}

///|
/// `x ^ y` for `x >= 0` (`exp(y * ln x)` with range-reduced series; `@math` is not
/// imported by this package).
fn sc_pow(x : Double, y : Double) -> Double {
  if x <= 0.0 {
    return 0.0
  }
  let ln2 = 0.6931471805599453
  // ln x = k ln2 + 2 atanh((m - 1) / (m + 1)), m in [0.75, 1.5)
  let mut m = x
  let mut k = 0.0
  while m < 0.75 {
    m = m * 2.0
    k = k - 1.0
  }
  while m >= 1.5 {
    m = m / 2.0
    k = k + 1.0
  }
  let z = (m - 1.0) / (m + 1.0)
  let z2 = z * z
  let mut term = z
  let mut sum = 0.0
  for i in 0..<12 {
    sum = sum + term / (2 * i + 1).to_double()
    term = term * z2
  }
  let t = y * (k * ln2 + 2.0 * sum)
  // exp t = 2^n * exp r, |r| <= ln2 / 2
  let n = (t / ln2).round()
  let r = t - n * ln2
  let mut e = 1.0
  let mut p = 1.0
  for i in 1..<16 {
    p = p * r / i.to_double()
    e = e + p
  }
  let mut scale = 1.0
  let steps = n.abs().to_int()
  for _ in 0..<steps {
    scale = scale * 2.0
  }
  if n < 0.0 {
    e / scale
  } else {
    e * scale
  }
}

///|
/// sRGB channels (0–255) and alpha (0–1) of a `#rrggbb[aa]` string.
fn sc_hex_rgb(hex : String) -> (Double, Double, Double, Double) {
  let digits : Array[Int32] = []
  for ch in hex {
    let c = ch.to_int()
    if c >= 48 && c <= 57 {
      digits.push(c - 48)
    } else if c >= 97 && c <= 102 {
      digits.push(c - 87)
    } else if c >= 65 && c <= 70 {
      digits.push(c - 55)
    }
  }
  if digits.length() < 6 {
    return (0.0, 0.0, 0.0, 1.0)
  }
  let alpha = if digits.length() >= 8 {
    (digits[6] * 16 + digits[7]).to_double() / 255.0
  } else {
    1.0
  }
  (
    (digits[0] * 16 + digits[1]).to_double(),
    (digits[2] * 16 + digits[3]).to_double(),
    (digits[4] * 16 + digits[5]).to_double(),
    alpha,
  )
}

///|
/// APCA-W3 lightness contrast (Lc) of `text_hex` on `bg_hex`. `token_entries` carries
/// no APCA value, so the token grid computes it here.
fn sc_apca(text_hex : String, bg_hex : String) -> Double {
  fn lum(r : Double, g : Double, b : Double) -> Double {
    let y = 0.2126729 * sc_pow(r / 255.0, 2.4) +
      0.7151522 * sc_pow(g / 255.0, 2.4) +
      0.072175 * sc_pow(b / 255.0, 2.4)
    if y < 0.022 {
      y + sc_pow(0.022 - y, 1.414)
    } else {
      y
    }
  }

  let (br, bg, bb, _) = sc_hex_rgb(bg_hex)
  let (tr, tg, tb, ta) = sc_hex_rgb(text_hex)
  // Translucent tokens are composited over the background first.
  let yt = lum(
    tr * ta + br * (1.0 - ta),
    tg * ta + bg * (1.0 - ta),
    tb * ta + bb * (1.0 - ta),
  )
  let yb = lum(br, bg, bb)
  if (yb - yt).abs() < 0.0005 {
    return 0.0
  }
  if yb > yt {
    let s = (sc_pow(yb, 0.56) - sc_pow(yt, 0.57)) * 1.14
    if s < 0.1 {
      0.0
    } else {
      (s - 0.027) * 100.0
    }
  } else {
    let s = (sc_pow(yb, 0.65) - sc_pow(yt, 0.62)) * 1.14
    if s > -0.1 {
      0.0
    } else {
      (s + 0.027) * 100.0
    }
  }
}

///|
/// Web `wcagLevel`.
fn sc_wcag_level(r : Double) -> String {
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
/// Web `apcaLevel`.
fn sc_apca_level(lc : Double) -> String {
  let a = lc.abs()
  if a >= 75.0 {
    "AAA"
  } else if a >= 60.0 {
    "AA"
  } else if a >= 45.0 {
    "AA-Large"
  } else {
    "Fail"
  }
}

///|
/// Inline pill / chip: a padded box carrying the Web `<span>` class string around one text run.
fn sc_chip(text : String, cls : String) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(class=cls, [@UiNative.label(text, class="text-current")])
}

///|
/// Web `levelBadge` (`UI.bAAA / bAA / bLarge / bFail`).
fn sc_level_badge(level : String) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  match level {
    "AAA" =>
      sc_chip(
        "AAA", "px-1.5 py-0.5 rounded-full text-[10.5px] font-bold bg-success-soft text-foreground border border-success whitespace-nowrap",
      )
    "AA" =>
      sc_chip(
        "AA", "px-1.5 py-0.5 rounded-full text-[10.5px] font-bold bg-accent text-accent-foreground border border-primary whitespace-nowrap",
      )
    "AA-Large" | "AA Large" =>
      sc_chip(
        "AA Large", "px-1.5 py-0.5 rounded-full text-[10.5px] font-bold bg-warning-soft text-foreground border border-warning whitespace-nowrap",
      )
    _ =>
      sc_chip(
        "Fail", "px-1.5 py-0.5 rounded-full text-[10.5px] font-bold bg-destructive-soft text-foreground border border-destructive whitespace-nowrap",
      )
  }
}

///|
/// Web `<button>` with a text label and a message.
fn sc_button(
  text : String,
  cls : String,
  msg : StudioMsg,
  testid? : String,
  key? : String,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.row_button(
    on_press=msg,
    testid?,
    key?,
    class=cls + " flex flex-row items-center justify-center",
    [@UiNative.label(text, class="text-current")],
  )
}

///|
/// Web `<button>` whose action has no native message yet (rendered, not wired).
fn sc_static_button(
  text : String,
  cls : String,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(class=cls + " flex flex-row items-center justify-center", [
    @UiNative.label(text, class="text-current"),
  ])
}

///|
/// Section heading block: `<div class="min-w-0"><h2/><p/></div>`.
fn sc_heading(
  title : String,
  desc : String,
  class~ : String = "min-w-0",
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(class~, [
    @UiNative.paragraph(title, class="text-base font-bold tracking-tight m-0"),
    @UiNative.paragraph(desc, class="text-xs text-muted-foreground mt-1 mb-0"),
  ])
}

///|
/// `#strip-hsl` / `#strip-oklch` (JS `stripHtml`).
fn render_step500_row(
  pairs : Array[@StudioCore.Step500Pair],
  use_oklch : Bool,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let cells : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for p in pairs {
    let sw = if use_oklch { p.oklch } else { p.naive }
    cells.push(
      @UiNative.row_button(
        on_press=InspectSwatch(p.name, sw),
        tooltip="\{p.name} 500 · \{sw.hex.to_upper()}",
        class="rounded-md p-2 text-center min-w-0 border border-border-soft hover:opacity-90 flex flex-col items-stretch bg-[\{sw.hex}] text-[\{sw.on_hex}]",
        [
          @UiNative.label(
            p.name,
            class="block text-[10px] font-bold truncate text-center",
          ),
          @UiNative.label(
            "L* \{sw.lab_l.round().to_int()}",
            class="block text-[10px] font-mono text-center",
          ),
          @UiNative.label(
            "\{sc_fixed(sw.wcag, 2)}:1",
            class="block text-[10px] font-mono font-bold text-center",
          ),
        ],
      ),
    )
  }
  @UiNative.box(class="grid grid-cols-3 2xl:grid-cols-6 gap-1.5", cells)
}

///|
/// `#svg-hsl` / `#svg-oklch` + `#legend-*` (JS `drawChart`).
///
/// The Web chart is an SVG with `viewBox="0 0 460 220"` scaled into a 433.5×220 box
/// (xMidYMid meet). The grid lines, dashed 50% rule, polylines and step markers are
/// rendered via a single `UiCanvas` (`HDB1`) view (`ramp-chart-hsl` / `ramp-chart-oklch`)
/// while axis labels stay crisp native labels.
fn render_ramp_chart(
  title : String,
  hues : Array[@StudioCore.HueRamp],
  hidden : Map[String, Bool],
  use_oklch : Bool,
  chart_w : Double,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  // SVG `viewBox="0 0 460 220"` in a `w-full h-[220px]` box (xMidYMid meet):
  // uniform scale, never above 1.
  let s = (chart_w / 460.0).min(1.0).max(0.25)
  let total_w = 460.0 * s
  let oy = (220.0 - 220.0 * s) / 2.0
  let pad_l = 34.0
  let pad_t = 14.0
  let plot_w = 460.0 - 34.0 - 14.0
  let plot_h = 220.0 - 14.0 - 28.0
  let step_labels = [
    "50", "100", "200", "300", "400", "500", "600", "700", "800", "900",
  ]
  let canvas_id = if use_oklch {
    RAMP_CHART_OKLCH_TESTID
  } else {
    RAMP_CHART_HSL_TESTID
  }
  let items : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
    @UiNative.with_class(
      @UiNative.canvas_view(key=canvas_id, testid=canvas_id),
      "absolute inset-0 w-full h-full",
    ),
  ]
  // y-axis labels
  for yv in [0.0, 25.0, 50.0, 75.0, 100.0] {
    let y = oy + (pad_t + plot_h * (1.0 - yv / 100.0)) * s
    items.push(
      @UiNative.label(
        sc_num(yv),
        key="y-\{sc_num(yv)}",
        class="absolute left-0 top-[\{sc_px(y - 5.7)}] w-[\{sc_px((pad_l - 6.0) * s)}] text-right text-[\{sc_px(9.5 * s)}] leading-[10.5px] text-foreground opacity-60",
      ),
    )
  }
  // x-axis labels (clamped within [0, total_w] and anchored inside 220px height)
  let x_lbl_w = (28.0 * s).max(20.0)
  for i in 0..<10 {
    let x = (pad_l + plot_w * i.to_double() / 9.0) * s
    let lx = (x - x_lbl_w / 2.0).max(0.0).min((total_w - x_lbl_w).max(0.0))
    items.push(
      @UiNative.label(
        step_labels[i],
        key="x-\{step_labels[i]}",
        class="absolute left-[\{sc_px(lx)}] bottom-[2px] w-[\{sc_px(x_lbl_w)}] text-center text-[\{sc_px(9.5 * s)}] leading-[10.5px] text-foreground opacity-60",
      ),
    )
  }

  let legend_chips : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for h in hues {
    let is_hidden = hidden.get(h.name).unwrap_or(false)
    let cls = if is_hidden {
      "inline-flex flex-row items-center gap-1.5 px-2 py-0.5 rounded-full text-[11px] font-semibold bg-transparent text-muted-foreground border border-border-soft line-through opacity-60"
    } else {
      "inline-flex flex-row items-center gap-1.5 px-2 py-0.5 rounded-full text-[11px] font-semibold bg-card text-foreground border border-border"
    }
    legend_chips.push(
      @UiNative.row_button(
        on_press=ToggleChartHue(h.name),
        testid="chart-legend-\{h.name}",
        key="chart-legend-\{h.name}",
        class=cls,
        [
          @UiNative.box(
            class="w-2.5 h-2.5 rounded-full shrink-0 inline-block border border-border-soft bg-[\{h.seed_hex}]",
            [],
          ),
          @UiNative.label(h.name, class="text-[11px] font-semibold"),
        ],
      ),
    )
  }

  @UiNative.box(
    class="p-4 rounded-lg bg-surface-under border border-border-soft flex flex-col gap-2 min-w-0",
    key=if use_oklch { "ramp-card-oklch" } else { "ramp-card-hsl" },
    [
      @UiNative.label(title, class="text-xs font-bold"),
      @UiNative.box(
        class="w-full h-[220px] block text-foreground flex flex-row justify-center",
        [
          @UiNative.box(
            class="relative w-[\{sc_px(total_w)}] h-[220px] shrink-0",
            items,
          ),
        ],
      ),
      // Web: `flex flex-wrap gap-1.5`, where the sixth chip misses the row by
      // 1.8px at the 1478px reference width; `gap-1` keeps all six on one line.
      @UiNative.box(class="flex flex-row flex-wrap gap-1", legend_chips),
    ],
  )
}

///|
fn[PProps] render_swatch_inspector(
  ctx : @Ui.ViewCtx[PProps],
  dispatch_ref : Ref[(StudioMsg) -> Unit],
  hue_name : String,
  sw : @StudioCore.SwatchInfo,
  surface_hex : String,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let cvd_chips : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for trip in @StudioCore.cvd_previews(sw.hex) {
    let on_c = trip.2
    cvd_chips.push(
      @UiNative.box(
        class="flex-1 min-w-0 p-2 rounded-md bg-[\{trip.1}] text-[\{on_c}] border border-border-soft flex flex-col gap-0.5",
        [
          @UiNative.label(
            trip.0,
            class="text-[10px] font-semibold text-[\{on_c}]",
          ),
          @UiNative.label(trip.1, class="text-[10px] font-mono text-[\{on_c}]"),
        ],
      ),
    )
  }

  @UiNative.box(
    class="w-full p-3.5 rounded-(--radius-panel) bg-panel border border-border flex flex-col gap-3",
    key="scales-swatch-inspector",
    testid="swatch-inspector",
    [
      @UiNative.box(
        class="w-full flex flex-row items-center justify-between gap-3",
        [
          @UiNative.box(class="flex flex-row items-center gap-3 min-w-0", [
            @UiNative.box(
              class="w-12 h-12 rounded-lg bg-[\{sw.hex}] text-[\{sw.on_hex}] border border-border flex items-center justify-center shrink-0",
              [
                @UiNative.label(
                  "Aa",
                  class="text-sm font-bold text-[\{sw.on_hex}]",
                ),
              ],
            ),
            @UiNative.box(class="flex flex-col gap-0.5 min-w-0", [
              @UiNative.label(
                "\{hue_name} · Step \{sw.step} (\{sw.hex})",
                class="text-sm font-bold text-foreground truncate",
              ),
              @UiNative.label(
                "OKLCH L=\{sw.oklch_l} · C=\{sw.oklch_c} · H=\{sw.oklch_h}°   |   CIELAB L* \{sw.lab_l}",
                class="text-xs font-mono text-muted-foreground",
              ),
              @UiNative.label(
                "vs surface \{surface_hex}: WCAG \{sw.wcag}:1 (\{sw.level}) · APCA Lc \{sw.apca}",
                class="text-xs font-mono text-foreground",
              ),
            ]),
          ]),
          @UiNative.box(class="flex flex-row items-center gap-1.5 shrink-0", [
            @UiKitComponents.button(
              ctx,
              "Copy HEX",
              variant="primary",
              size="sm",
              on_press=fn(_) {
                (dispatch_ref.val)(CopyText("Swatch HEX", sw.hex))
              },
            ),
            @UiKitComponents.button(
              ctx,
              "Close",
              variant="outline",
              size="sm",
              on_press=fn(_) { (dispatch_ref.val)(ClearSwatchInspector) },
            ),
          ]),
        ],
      ),
      @UiNative.box(class="w-full flex flex-row gap-2", cvd_chips),
    ],
  )
}

///|
/// Section 3: `#matrix-table` + `#matrix-detail` (JS `renderMatrix` / `matrixFocus`).
/// The Web hover/focus cross-highlight is driven by `selected_matrix_cell` natively.
fn render_matrix_section(m : StudioModel) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let snap = m.snapshot
  let steps = snap.hues[0].accessible
  let apca_mode = m.matrix_mode == "apca"
  let (sel_r, sel_c) = m.selected_matrix_cell
  let dot = fn(hex : String) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
    @UiNative.box(
      class="inline-block w-1.5 h-1.5 rounded-full mr-0.5 align-middle shrink-0 bg-[\{hex}]",
      [],
    )
  }
  let rows : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []

  // <thead>
  let hdr_cells : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
    @UiNative.box(
      class="p-0.5 text-center font-mono text-muted-foreground font-normal whitespace-nowrap min-w-0",
      [],
    ),
  ]
  for c in 0..<steps.length() {
    let cls = if c == sel_c {
      "p-0.5 text-center font-mono text-foreground font-bold bg-hover rounded whitespace-nowrap"
    } else {
      "p-0.5 text-center font-mono text-muted-foreground font-normal whitespace-nowrap"
    }
    hdr_cells.push(
      @UiNative.box(
        key="matrix-h-\{c}",
        class="\{cls} min-w-0 flex flex-row items-center justify-center",
        [
          dot(steps[c].hex),
          @UiNative.label(steps[c].step, class="text-[9.5px]"),
        ],
      ),
    )
  }
  rows.push(
    @UiNative.box(key="matrix-hdr", class="grid grid-cols-11 w-full", hdr_cells),
  )

  // <tbody>
  for r in 0..<snap.accent_matrix.length() {
    let row_vals = snap.accent_matrix[r]
    let th_cls = if r == sel_r {
      "p-0.5 text-right font-mono text-foreground whitespace-nowrap font-bold bg-hover rounded"
    } else {
      "p-0.5 text-right font-mono text-muted-foreground whitespace-nowrap font-normal"
    }
    let cells : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
      @UiNative.box(
        key="matrix-rh-\{r}",
        class="\{th_cls} min-w-0 flex flex-row items-center justify-end",
        [
          dot(steps[r].hex),
          @UiNative.label(steps[r].step, class="text-[9.5px]"),
        ],
      ),
    ]
    for c in 0..<row_vals.length() {
      let (w, apca) = row_vals[c]
      let selected = r == sel_r && c == sel_c
      let td_cls = if selected {
        "p-0.5 rounded bg-primary"
      } else if r == sel_r || c == sel_c {
        "p-0.5 rounded bg-hover"
      } else {
        "p-0.5 rounded"
      }
      let level = if apca_mode { sc_apca_level(apca) } else { sc_wcag_level(w) }
      let cell_cls = match level {
        "AAA" =>
          "w-full min-w-0 overflow-hidden text-center py-1 px-0.5 rounded font-mono font-semibold bg-success-soft text-foreground"
        "AA" =>
          "w-full min-w-0 overflow-hidden text-center py-1 px-0.5 rounded font-mono font-semibold bg-accent text-accent-foreground"
        "AA-Large" =>
          "w-full min-w-0 overflow-hidden text-center py-1 px-0.5 rounded font-mono font-semibold bg-warning-soft text-foreground"
        _ =>
          "w-full min-w-0 overflow-hidden text-center py-1 px-0.5 rounded font-mono font-semibold bg-surface-under text-muted-foreground opacity-60"
      }
      let val_text = if apca_mode {
        "\{apca.abs().round().to_int()}"
      } else {
        sc_fixed(w, 1)
      }
      cells.push(
        @UiNative.row_button(
          on_press=SelectMatrixCell(r, c),
          selected~,
          key="matrix-\{r}-\{c}",
          testid="matrix-\{r}-\{c}",
          class="\{td_cls} min-w-0 flex flex-col",
          [
            @UiNative.box(class=cell_cls, [
              @UiNative.label(
                val_text,
                class="text-center text-[10px] max-w-full truncate",
              ),
            ]),
          ],
        ),
      )
    }
    rows.push(
      @UiNative.box(
        key="matrix-row-\{r}",
        class="grid grid-cols-11 w-full",
        cells,
      ),
    )
  }

  // #matrix-detail
  let detail_children : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = if sel_r >=
    0 &&
    sel_c >= 0 &&
    sel_r < steps.length() &&
    sel_c < steps.length() &&
    sel_r < snap.accent_matrix.length() &&
    sel_c < snap.accent_matrix[sel_r].length() {
    let fg = steps[sel_r]
    let bg = steps[sel_c]
    let (w, a) = snap.accent_matrix[sel_r][sel_c]
    [
      @UiNative.box(
        class="inline-flex flex-row items-center justify-center w-10 h-8 rounded-md font-bold text-xs border border-border-soft shrink-0 bg-[\{bg.hex}] text-[\{fg.hex}]",
        [@UiNative.label("Aa", class="text-current")],
      ),
      @UiNative.box(class="flex flex-col min-w-0 gap-0.5", [
        @UiNative.box(
          class="flex flex-row flex-wrap items-baseline gap-x-[3px]",
          [
            @UiNative.label("Text", class="text-current"),
            @UiNative.label(fg.step, class="text-foreground font-semibold"),
            @UiNative.label("(\{fg.hex.to_upper()}) on", class="text-current"),
            @UiNative.label(bg.step, class="text-foreground font-semibold"),
            @UiNative.label("(\{bg.hex.to_upper()})", class="text-current"),
          ],
        ),
        @UiNative.box(
          class="flex flex-row flex-wrap items-center gap-x-[3px]",
          [
            @UiNative.label("WCAG", class="text-current"),
            @UiNative.label(
              "\{sc_fixed(w, 2)}:1",
              class="text-foreground font-semibold",
            ),
            sc_level_badge(sc_wcag_level(w)),
            @UiNative.label("· APCA Lc", class="text-current"),
            @UiNative.label(
              sc_fixed(a, 1),
              class="text-foreground font-semibold",
            ),
            sc_level_badge(sc_apca_level(a)),
          ],
        ),
      ]),
    ]
  } else {
    [@UiNative.label("Hover a cell to see the pair.", class="text-current")]
  }

  let seg_on = "px-2 py-1 rounded-md text-[11px] font-semibold border-0 bg-primary text-primary-foreground shadow-sm"
  let seg_off = "px-2 py-1 rounded-md text-[11px] font-semibold border-0 bg-transparent text-muted-foreground hover:text-foreground"

  @UiNative.box(
    class="xl:col-span-5 p-5 rounded-xl bg-card border border-border flex flex-col gap-3 min-w-0",
    [
      @UiNative.box(class="flex flex-row items-start justify-between gap-2", [
        sc_heading(
          "3. Accent 10×10 Pairing Matrix", "Row = text step, column = background step. Hover to cross-highlight; click to inspect.",
        ),
        @UiNative.box(
          class="inline-flex flex-row gap-1 p-1 rounded-lg bg-elevated border border-border-soft shrink-0",
          [
            sc_button(
              "WCAG",
              if apca_mode {
                seg_off
              } else {
                seg_on
              },
              SetMatrixMode("wcag"),
            ),
            sc_button(
              "APCA",
              if apca_mode {
                seg_on
              } else {
                seg_off
              },
              SetMatrixMode("apca"),
            ),
          ],
        ),
      ]),
      @UiNative.box(class="overflow-x-auto", [
        @UiNative.box(class="w-full text-[10.5px] flex flex-col", rows),
      ]),
      @UiNative.box(
        class="p-2.5 rounded-lg bg-surface-under border border-border-soft text-[11px] text-muted-foreground min-h-[44px] flex flex-row items-center gap-2.5",
        detail_children,
      ),
      @UiNative.box(
        class="flex flex-row flex-wrap gap-1.5 text-[10.5px] text-muted-foreground",
        [
          sc_chip(
            "≥ 7 AAA", "px-1.5 py-0.5 rounded bg-success-soft text-foreground",
          ),
          sc_chip(
            "≥ 4.5 AA", "px-1.5 py-0.5 rounded bg-accent text-accent-foreground",
          ),
          sc_chip(
            "≥ 3 UI", "px-1.5 py-0.5 rounded bg-warning-soft text-foreground",
          ),
          sc_chip("< 3 fail", "px-1.5 py-0.5 rounded bg-surface-under"),
        ],
      ),
    ],
  )
}

///|
/// Section 4: `[data-ds-preview]` mini-workspace (static Web markup).
fn render_live_component_preview(
  m : StudioModel,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let snap = m.snapshot
  let pass = snap.audit_passed == snap.audit_total
  let pill_text = "\{snap.audit_passed}/\{snap.audit_total}" +
    (if pass { " pass" } else { " pass · review" })
  let pill_cls = if pass {
    "px-2 py-0.5 rounded-full text-[11px] font-bold bg-success-soft text-foreground border border-success shrink-0"
  } else {
    "px-2 py-0.5 rounded-full text-[11px] font-bold bg-destructive-soft text-foreground border border-destructive shrink-0"
  }
  let nav_item = fn(text : String) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
    @UiNative.box(
      class="px-2.5 py-1.5 rounded-(--radius-control) text-muted-foreground",
      [@UiNative.label(text, class="text-current")],
    )
  }
  let status = fn(
    cls : String,
    title : String,
    detail : String,
  ) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
    @UiNative.box(class=cls, [
      @UiNative.label(title, class="font-semibold text-foreground"),
      @UiNative.label(detail, class="text-[11px] text-muted-foreground"),
    ])
  }
  @UiNative.box(
    class="xl:col-span-7 p-5 rounded-xl bg-card border border-border flex flex-col gap-3 min-w-0",
    [
      @UiNative.box(class="flex flex-row items-center justify-between gap-2", [
        sc_heading(
          "4. Live Component Preview", "Compiled with your DesignSystemSpec (colors, spacing, radii, borders, fonts, shadows) and CVD simulation.",
        ),
        sc_chip(pill_text, pill_cls),
      ]),
      // [data-ds-preview]: the only part of this view the Web compiles with the
      // user's DesignSystemSpec (the rest is studio chrome).
      @UiNative.theme_scope(
        "preview",
        class="flex flex-col sm:flex-row rounded-(--radius-card) border border-border overflow-hidden bg-background text-foreground font-sans shadow-(--shadow-card)",
        [
          @UiNative.box(
            class="w-full sm:w-[160px] shrink-0 bg-sidebar text-sidebar-foreground border-b sm:border-b-0 sm:border-r border-border-soft p-3 flex flex-col gap-1 text-xs",
            [
              @UiNative.box(class="font-bold px-2.5 py-1.5 text-foreground", [
                @UiNative.label("Workspace", class="text-current"),
              ]),
              @UiNative.box(
                class="px-2.5 py-1.5 rounded-(--radius-control) bg-accent text-accent-foreground font-semibold",
                [@UiNative.label("Appearance", class="text-current")],
              ),
              nav_item("Color Scales"),
              nav_item("WCAG Audit"),
              nav_item("CSS Export"),
            ],
          ),
          @UiNative.box(class="flex-1 min-w-0 p-4 flex flex-col gap-3.5", [
            @UiNative.box(class="flex flex-row flex-wrap items-center gap-2", [
              sc_static_button(
                "Primary Action", "px-3.5 py-1.5 rounded-(--radius-control) bg-primary text-primary-foreground text-xs font-semibold border-0 hover:opacity-90",
              ),
              sc_static_button(
                "Secondary", "px-3.5 py-1.5 rounded-(--radius-control) bg-secondary text-secondary-foreground border border-border text-xs font-semibold hover:opacity-90",
              ),
              sc_static_button(
                "Delete", "px-3.5 py-1.5 rounded-(--radius-control) bg-destructive text-destructive-foreground text-xs font-semibold border-0 hover:opacity-90",
              ),
            ]),
            @UiNative.box(
              class="w-full px-3 py-1.5 rounded-(--radius-control) bg-control text-foreground border border-border text-xs",
              [
                @UiNative.label(
                  "Focus me to inspect the ring contrast",
                  class="text-current",
                ),
              ],
            ),
            @UiNative.box(class="grid grid-cols-2 gap-2 text-xs", [
              status(
                "p-2.5 rounded-(--radius-panel) bg-success-soft border border-success",
                "Success", "Contrast verified",
              ),
              status(
                "p-2.5 rounded-(--radius-panel) bg-warning-soft border border-warning",
                "Warning", "Perceptually aligned",
              ),
              status(
                "p-2.5 rounded-(--radius-panel) bg-destructive-soft border border-destructive",
                "Danger", "Auto on-danger text",
              ),
              status(
                "p-2.5 rounded-(--radius-panel) bg-info-soft border border-info",
                "Info", "OKLCH gamut mapped",
              ),
            ]),
            @UiNative.box(
              class="h-14 px-3 pt-2 pb-1.5 rounded-(--radius-panel) bg-surface-under border border-border-soft flex flex-row items-end gap-2",
              [
                @UiNative.box(class="flex-1 rounded-t bg-chart-1 h-[88%]", []),
                @UiNative.box(class="flex-1 rounded-t bg-chart-2 h-[64%]", []),
                @UiNative.box(class="flex-1 rounded-t bg-chart-3 h-[78%]", []),
                @UiNative.box(class="flex-1 rounded-t bg-chart-4 h-[52%]", []),
                @UiNative.box(class="flex-1 rounded-t bg-chart-5 h-[95%]", []),
              ],
            ),
            @UiNative.box(
              class="text-xs text-muted-foreground flex flex-row flex-wrap items-center justify-between gap-2",
              [
                @UiNative.box(
                  class="flex flex-row items-baseline gap-x-[3px]",
                  [
                    @UiNative.label("Accent link:", class="text-current"),
                    @UiNative.label(
                      "Inspect audit ↓",
                      class="text-text-accent font-semibold underline",
                    ),
                  ],
                ),
                @UiNative.label(
                  "Tertiary caption",
                  class="text-tertiary-foreground text-[11px]",
                ),
              ],
            ),
          ]),
        ],
      ),
    ],
  )
}

///|
/// Section 5: `#token-filter` + `#token-grid` (JS `renderTokens`).
fn[PProps] render_tokens_section(
  ctx : @Ui.ViewCtx[PProps],
  m : StudioModel,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let q = m.token_filter.trim().to_lower()
  let surface_hex = m.snapshot.surface_hex
  let chips : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for entry in m.snapshot.token_entries {
    let (name, hex, _on, wcag) = entry
    if !(q.is_empty() || name.contains(q)) {
      continue
    }
    let lc = sc_apca(hex, surface_hex).abs().round().to_int()
    chips.push(
      @UiNative.box(
        key="token-\{name}",
        tooltip="--color-\{name}",
        class="flex flex-row items-center gap-2 p-1.5 rounded-lg border border-border-soft bg-card hover:bg-hover text-left min-w-0 w-full",
        [
          @UiNative.box(
            class="w-7 h-7 rounded-md border border-border-soft shrink-0 inline-block bg-[\{hex}]",
            [],
          ),
          @UiNative.box(class="flex flex-col min-w-0 flex-1", [
            @UiNative.label(
              name,
              class="text-[11px] font-mono font-semibold text-foreground truncate",
            ),
            @UiNative.label(
              "\{hex.to_upper()} · \{sc_fixed(wcag, 2)}:1 · Lc \{lc}",
              class="text-[10px] font-mono text-muted-foreground truncate",
            ),
          ]),
        ],
      ),
    )
  }
  if chips.is_empty() {
    chips.push(
      @UiNative.paragraph(
        "No token matches “\{q}”.",
        key="token-empty",
        class="text-[11px] text-muted-foreground px-1 m-0 leading-snug",
      ),
    )
  }

  @UiNative.box(
    class="p-5 rounded-xl bg-card border border-border flex flex-col gap-3",
    [
      @UiNative.box(
        class="flex flex-row flex-wrap items-baseline justify-between gap-2",
        [
          sc_heading(
            "5. Semantic Tokens", "All generated Tailwind v4 / shadcn tokens for the active mode, measured against the surface. Click any token to inspect.",
          ),
          @UiNative.input(
            ctx,
            value=m.token_filter,
            placeholder="Filter tokens…",
            on_input=fn(v) { (m.dispatch_ref.val)(SetTokenFilter(v)) },
            testid="token-filter-input",
            class="w-[200px] px-3 py-1.5 rounded-lg bg-control text-foreground border border-border text-xs outline-none focus:ring-2 focus:ring-ring",
          ),
        ],
      ),
      @UiNative.box(
        class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 2xl:grid-cols-4 gap-1.5",
        chips,
      ),
    ],
  )
}

///|
/// Section 6: audit `<table>` (JS `renderAudit`). The Web table uses auto table
/// layout; the measured column widths of the 1420pt layout are used for the
/// Sample / WCAG / APCA / Level columns and the Pair column takes the rest.
fn render_audit_section(m : StudioModel) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let col = [
    "flex-1 min-w-0", "w-[59.8px] shrink-0", "w-[70.3px] shrink-0", "w-[52.9px] shrink-0",
    "w-[92.6px] shrink-0",
  ]
  let heads = ["Pair", "Sample", "WCAG 2.1", "APCA Lc", "Level"]
  let head_cells : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for i in 0..<heads.length() {
    head_cells.push(
      @UiNative.box(
        class="py-2 px-2 border-b border-border font-semibold \{col[i]} flex flex-col justify-center",
        [@UiNative.paragraph(heads[i])],
      ),
    )
  }
  let rows : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
    @UiNative.box(
      key="audit-hdr",
      class="text-muted-foreground text-left flex flex-row items-stretch",
      head_cells,
    ),
  ]
  for a in m.snapshot.audits {
    rows.push(
      @UiNative.box(
        key="audit-\{a.pair}",
        class="hover:bg-hover flex flex-row items-stretch",
        [
          @UiNative.box(
            class="py-2 px-2 border-b border-border-soft font-mono text-[11px] \{col[0]} flex flex-col justify-center",
            [@UiNative.paragraph(a.pair)],
          ),
          @UiNative.box(
            class="py-2 px-2 border-b border-border-soft \{col[1]} flex flex-col justify-center items-start",
            [
              @UiNative.box(
                class="inline-flex flex-row items-center justify-center px-2 py-0.5 rounded font-bold text-[11px] border border-border-soft bg-[\{a.bg_hex}] text-[\{a.fg_hex}]",
                [@UiNative.label("Aa", class="text-current")],
              ),
            ],
          ),
          @UiNative.box(
            class="py-2 px-2 border-b border-border-soft font-mono text-[11px] \{col[2]} flex flex-col justify-center",
            [
              @UiNative.box(class="flex flex-row flex-wrap gap-x-[6.6px]", [
                @UiNative.label(
                  "\{sc_fixed(a.wcag, 2)}:1",
                  class="text-foreground font-semibold",
                ),
                @UiNative.label(
                  "≥ \{sc_num(a.required)}",
                  class="text-muted-foreground",
                ),
              ]),
            ],
          ),
          @UiNative.box(
            class="py-2 px-2 border-b border-border-soft font-mono text-[11px] \{col[3]} flex flex-col justify-center",
            [@UiNative.label(sc_fixed(a.apca, 1), class="text-current")],
          ),
          @UiNative.box(
            class="py-2 px-2 border-b border-border-soft whitespace-nowrap \{col[4]} flex flex-row items-center gap-x-[3px]",
            [
              sc_level_badge(a.level),
              @UiNative.label(if a.passed { "✓" } else { "✗ below target" }),
            ],
          ),
        ],
      ),
    )
  }
  @UiNative.box(
    class="p-5 rounded-xl bg-card border border-border flex flex-col gap-3 min-w-0",
    [
      sc_heading(
        "6. Semantic Foreground / Background Audit",
        "Thresholds follow the selected contrast target. Toggle the WCAG solver to compare raw Codex mixing. Click a row to inspect its foreground.",
        class="",
      ),
      @UiNative.box(class="overflow-x-auto", [
        @UiNative.box(class="w-full text-xs flex flex-col", rows),
      ]),
    ],
  )
}

///|
/// Section 7: `#export` (HOLT one-click export, `#export-tabs`, `#css-out`, import).
fn[PProps] render_export_section(
  ctx : @Ui.ViewCtx[PProps],
  m : StudioModel,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let slug = @StudioCore.slugify(m.config.name)
  let exports : Array[(String, String, String)] = [
    ("Tailwind v4 CSS", "tailwind.css", "css"),
    ("shadcn OKLCH vars", "shadcn.css", "shadcn-css"),
    ("Codex Desktop vars", "codex.css", "codex-css"),
    ("HOLT DesignSystemSpec JSON", "holt.design-system.json", "holt-json"),
    ("HOLT MoonBit", "design_system.mbt", "mbt"),
    ("DesignSystem JSON", "design-system.json", "ds-json"),
    ("MoonBit ThemeSeed", "theme.mbt", "theme-mbt"),
    ("Studio config", "studio.json", "bundle-json"),
    ("Compiled page CSS", "page.css", "page-css"),
  ]
  let active_format = match m.export_format {
    "shadcn-css"
    | "codex-css"
    | "holt-json"
    | "mbt"
    | "ds-json"
    | "theme-mbt"
    | "bundle-json"
    | "page-css" => m.export_format
    _ => "css"
  }
  let (_active_label, active_ext, active_code) = export_payload(
    m, active_format,
  )
  let tab_on = "px-2.5 py-1.5 rounded-lg text-xs font-semibold border border-primary bg-primary text-primary-foreground"
  let tab_off = "px-2.5 py-1.5 rounded-lg text-xs font-semibold border border-border bg-secondary text-secondary-foreground hover:bg-hover"
  let tabs : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for e in exports {
    let (label, _ext, format) = e
    let cls = if format == active_format { tab_on } else { tab_off }
    tabs.push(
      sc_button(
        label,
        cls,
        SetExportFormat(format),
        testid="export-tab-\{format}",
        key="export-tab-\{format}",
      ),
    )
  }

  let fn_name_sb = StringBuilder()
  for ch in slug {
    fn_name_sb.write_char(if ch == '-' { '_' } else { ch })
  }
  let fn_name = fn_name_sb.to_string() + "_design_system"
  let pinned = m.config.pinned_slots.length()
  let holt_meta = (if m.config.is_dark { "dark" } else { "light" }) +
    " active · " +
    (if pinned > 0 { "\{pinned} pinned" } else { "solver-driven" }) +
    " · \{m.snapshot.token_count} tokens"

  let btn_secondary = "px-3 py-1.5 rounded-lg bg-secondary text-secondary-foreground border border-border text-xs font-semibold hover:bg-hover"
  let btn_primary = "px-3 py-1.5 rounded-lg bg-primary text-primary-foreground border-0 text-xs font-semibold hover:opacity-90"
  let holt_primary = "flex-1 px-2.5 py-1.5 rounded-lg bg-primary text-primary-foreground border-0 text-[11px] font-semibold hover:opacity-90 active:scale-[0.97]"
  let holt_secondary = "px-2.5 py-1.5 rounded-lg bg-secondary text-secondary-foreground border border-border text-[11px] font-semibold hover:bg-hover"

  @UiNative.box(
    class="p-5 rounded-xl bg-card border border-border flex flex-col gap-3 min-w-0",
    [
      @UiNative.box(
        class="flex flex-row flex-wrap items-start justify-between gap-2",
        [
          sc_heading(
            "7. Export, Share & Import", "Every format is generated by MoonBit from the same DesignSystemSpec.",
          ),
          @UiNative.box(class="flex flex-row gap-1.5", [
            sc_button(
              "Copy",
              btn_secondary,
              CopyExport(active_format),
              testid="copy-active-export-btn",
            ),
            sc_button(
              "Download",
              btn_primary,
              DownloadExport(active_format),
              testid="download-active-export-btn",
            ),
          ]),
        ],
      ),
      // #holt-export
      @UiNative.box(
        class="p-4 rounded-xl bg-accent border border-primary flex flex-col gap-3",
        [
          @UiNative.box(
            class="flex flex-row flex-wrap items-start justify-between gap-2",
            [
              @UiNative.box(class="min-w-0 flex flex-col gap-0.5", [
                @UiNative.label(
                  "HOLT one-click export",
                  class="text-[10.5px] font-semibold uppercase tracking-wider text-text-accent",
                ),
                @UiNative.box(
                  class="text-sm font-bold tracking-tight m-0 flex flex-row flex-wrap items-baseline gap-x-[4px]",
                  [
                    @UiNative.label("Complete", class="text-current"),
                    @UiNative.label("DesignSystemSpec", class="font-mono"),
                    @UiNative.label("for HOLT", class="text-current"),
                  ],
                ),
                @UiNative.paragraph(
                  "Light + dark tokens under HOLT names (accent is the fill, muted is text), spacing, radii, corner curve, borders, fonts, type scale, shadows, durations, and springs.",
                  class="text-[11.5px] text-muted-foreground m-0 leading-snug",
                ),
              ]),
              sc_chip(
                holt_meta, "px-2 py-0.5 rounded-full text-[10.5px] font-mono font-semibold bg-card text-muted-foreground border border-border shrink-0",
              ),
            ],
          ),
          @UiNative.box(class="grid grid-cols-1 sm:grid-cols-2 gap-2", [
            @UiNative.box(
              class="p-3 rounded-lg bg-card border border-border flex flex-col gap-2 min-w-0",
              [
                @UiNative.label(
                  "DesignSystemSpec JSON",
                  class="text-xs font-semibold",
                ),
                @UiNative.paragraph(
                  "DesignSystemSpec::from_json_str(json, base=@style.default_design_system())",
                  class="text-[10.5px] font-mono text-muted-foreground leading-snug break-all",
                ),
                @UiNative.box(class="flex flex-row gap-1.5 mt-auto", [
                  sc_button(
                    "Copy JSON",
                    holt_primary,
                    CopyExport("holt-json"),
                    testid="copy-holt-json-btn",
                  ),
                  sc_button(
                    "Download",
                    holt_secondary,
                    DownloadExport("holt-json"),
                  ),
                ]),
              ],
            ),
            @UiNative.box(
              class="p-3 rounded-lg bg-card border border-border flex flex-col gap-2 min-w-0",
              [
                @UiNative.label("MoonBit source", class="text-xs font-semibold"),
                @UiNative.paragraph(
                  "pub fn \{fn_name}() -> @style.DesignSystemSpec",
                  class="text-[10.5px] font-mono text-muted-foreground leading-snug break-all",
                ),
                @UiNative.box(class="flex flex-row gap-1.5 mt-auto", [
                  sc_button(
                    "Copy MoonBit",
                    holt_primary,
                    CopyExport("mbt"),
                    testid="copy-mbt-btn",
                  ),
                  sc_button("Download", holt_secondary, DownloadExport("mbt")),
                ]),
              ],
            ),
          ]),
        ],
      ),
      // #export-tabs
      @UiNative.box(class="flex flex-row flex-wrap gap-1.5", tabs),
      @UiNative.box(
        class="flex flex-row items-center justify-between gap-2 text-[11px] text-muted-foreground",
        [
          @UiNative.label("\{slug}.\{active_ext}", class="font-mono truncate"),
          @UiNative.label(sc_fmt_bytes(active_code), class="font-mono shrink-0"),
        ],
      ),
      // #css-out
      @UiNative.scroll(
        class="m-0 p-3.5 rounded-lg bg-code text-code-foreground border border-border text-[11px] font-mono h-[340px] overflow-auto whitespace-pre",
        [@UiNative.paragraph(active_code, selectable=true)],
      ),
      @UiNative.box(
        class="pt-2 border-t border-border-soft flex flex-col gap-2",
        [
          @UiNative.box(
            class="flex flex-row flex-wrap items-center justify-between gap-2",
            [
              @UiNative.label("Import a theme", class="text-xs font-semibold"),
              @UiNative.box(
                class="text-[11px] text-muted-foreground flex flex-row items-baseline gap-x-[3px]",
                [
                  @UiNative.label(
                    "Studio JSON or a shared",
                    class="text-current",
                  ),
                  @UiNative.label("#theme=", class="font-mono"),
                  @UiNative.label("link", class="text-current"),
                ],
              ),
            ],
          ),
          @UiNative.text_area(
            ctx,
            value=m.import_json_text,
            placeholder="Paste studio JSON or a share URL…",
            on_input=fn(v) { (m.dispatch_ref.val)(SetImportJson(v)) },
            testid="import-json-input",
            class="w-full h-[55.5px] px-3 py-2 rounded-lg bg-control text-foreground border border-border text-[11px] font-mono outline-none resize-y focus:ring-2 focus:ring-ring",
          ),
          @UiNative.box(class="flex flex-row flex-wrap gap-1.5", [
            sc_button(
              "Import",
              btn_primary,
              ImportThemeJson,
              testid="import-theme-btn",
            ),
            sc_button(
              "Open file…",
              btn_secondary,
              GalleryShowToast(
                "Import JSON", "Paste DesignSystemSpec or Studio JSON above and click Import",
              ),
            ),
            sc_button(
              "Copy share link",
              btn_secondary,
              CopyExport("bundle-json"),
            ),
          ]),
        ],
      ),
    ],
  )
}

///|
/// Content width of one Section 1 chart card for the current window: workspace
/// (`max-w-[1440px] p-8`) → section (`p-5` + border) → `grid-cols-1
/// xl:grid-cols-2 gap-4` → card (`p-4` + border).
fn scales_chart_width_for(viewport_w : Double) -> Double {
  let narrow = viewport_w < 900.0
  let sb = if narrow { 280.0 } else { 348.0 }
  let pad = if narrow { 32.0 } else { 64.0 }
  let ws = (viewport_w - sb).min(1440.0)
  let inner = ws - pad - 42.0
  let col = if viewport_w >= 1280.0 { (inner - 16.0) / 2.0 } else { inner }
  let raw = (col - 34.0).max(120.0)
  if raw >= 460.0 {
    460.0
  } else {
    ((raw / 64.0).floor() * 64.0).max(120.0)
  }
}

///|
fn scales_chart_width(m : StudioModel) -> Double {
  scales_chart_width_for(m.viewport_w)
}

///|
fn scales_chart_scale(viewport_w : Double) -> Double {
  (scales_chart_width_for(viewport_w) / 460.0).min(1.0).max(0.25)
}

///|
fn render_scales_sec1(
  snap : @StudioCore.StudioSnapshot,
  chart_hidden_hues : Map[String, Bool],
  viewport_w : Double,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let cw = scales_chart_width_for(viewport_w)
  @UiNative.box(
    key="scales-sec1",
    class="p-5 rounded-xl bg-card border border-border flex flex-col gap-4",
    [
      @UiNative.box(
        class="flex flex-row flex-wrap items-baseline justify-between gap-2",
        [
          sc_heading(
            "1. Perceptual Lightness: Naive HSL vs. OKLCH Contrast Solver", "Same HSL lightness makes amber glare and blue sink. Solving each step in OKLCH against a WCAG target puts every hue on one perceptual curve. Hover the charts for values; click a legend chip to toggle a hue.",
          ),
          sc_chip(
            "CIELAB L* (0–100)", "px-2.5 py-0.5 rounded-full text-[11px] font-semibold bg-accent text-accent-foreground border border-border",
          ),
        ],
      ),
      @UiNative.box(class="grid grid-cols-1 md:grid-cols-2 gap-3", [
        @UiNative.box(
          class="p-3.5 rounded-lg bg-surface-under border border-border-soft flex flex-col gap-2 min-w-0",
          [
            @UiNative.box(
              class="flex flex-row items-center justify-between gap-2 text-xs font-semibold",
              [
                @UiNative.label("Naive HSL — step 500", class="text-current"),
                @UiNative.label(
                  "inconsistent contrast",
                  class="text-[11px] text-muted-foreground",
                ),
              ],
            ),
            render_step500_row(snap.step500_pairs, false),
          ],
        ),
        @UiNative.box(
          class="p-3.5 rounded-lg bg-surface-under border border-border-soft flex flex-col gap-2 min-w-0",
          [
            @UiNative.box(
              class="flex flex-row items-center justify-between gap-2 text-xs font-semibold",
              [
                @UiNative.label(
                  "OKLCH solver — step 500 (target 4.55:1)",
                  class="text-current",
                ),
                @UiNative.label(
                  "uniform L* & AA",
                  class="text-[11px] text-text-accent font-semibold",
                ),
              ],
            ),
            render_step500_row(snap.step500_pairs, true),
          ],
        ),
      ]),
      @UiNative.box(class="grid grid-cols-1 xl:grid-cols-2 gap-4", [
        render_ramp_chart(
          "Naive HSL ramp (jagged L* across hues)",
          snap.hues,
          chart_hidden_hues,
          false,
          cw,
        ),
        render_ramp_chart(
          "OKLCH contrast-solved (aligned L* across hues)",
          snap.hues,
          chart_hidden_hues,
          true,
          cw,
        ),
      ]),
    ],
  )
}

///|
fn render_scales_sec2_head() -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(
    key="scales-sec2-head",
    class="flex flex-row flex-wrap items-baseline justify-between gap-2",
    [
      sc_heading(
        "2. Multi-Hue Accessible Palette (50–900)", "Click any swatch for HEX / OKLCH / Lab / WCAG / APCA and CVD previews. Step 400 ≥ 3:1 UI, 500 ≥ 4.5:1 AA, 700 ≥ 7:1 AAA against the active surface.",
      ),
      @UiNative.box(class="flex flex-row flex-wrap gap-1.5 text-[11px]", [
        sc_chip(
          "400 ≥ 3:1", "px-2 py-0.5 rounded-full bg-warning-soft text-foreground border border-warning font-semibold",
        ),
        sc_chip(
          "500 ≥ 4.5:1", "px-2 py-0.5 rounded-full bg-accent text-accent-foreground border border-primary font-semibold",
        ),
        sc_chip(
          "700 ≥ 7:1", "px-2 py-0.5 rounded-full bg-success-soft text-foreground border border-success font-semibold",
        ),
      ]),
    ],
  )
}

///|
fn render_scales_hue_header(
  snap : @StudioCore.StudioSnapshot,
  narrow~ : Bool = false,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let step_targets = [
    "1.06", "1.18", "1.48", "2.1", "3.05", "4.55", "6", "7.1", "9.6", "13",
  ]
  let head_cells : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  if snap.hues.length() > 0 {
    let first = snap.hues[0].accessible
    let count = if narrow && first.length() > 5 { 5 } else { first.length() }
    for i in 0..<count {
      let target = if i < step_targets.length() { step_targets[i] } else { "" }
      head_cells.push(
        @UiNative.box(
          class="text-center font-semibold truncate flex flex-row justify-center gap-x-[6px]",
          [
            @UiNative.label(first[i].step),
            @UiNative.label("\{target}:1", class="opacity-70"),
          ],
        ),
      )
    }
  }
  let cols_cls = if narrow { "grid-cols-5" } else { "grid-cols-10" }
  @UiNative.box(
    key="hue-row-header",
    class="flex flex-row items-center gap-1.5 text-[10px] text-muted-foreground font-mono",
    [
      @UiNative.box(class="w-[84px] shrink-0", []),
      @UiNative.box(class="flex-1 grid \{cols_cls} gap-1.5", head_cells),
    ],
  )
}

///|
fn render_scales_hue_row(
  h : @StudioCore.HueRamp,
  selected_step : String?,
  narrow~ : Bool = false,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let chips : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for sw in h.accessible {
    let is_selected = selected_step == Some(sw.step)
    let ring_cls = if is_selected { " ring-2 ring-ring" } else { "" }
    chips.push(
      @UiNative.row_button(
        on_press=InspectSwatch(h.name, sw),
        selected=is_selected,
        key="swatch-\{h.name}-\{sw.step}",
        testid="swatch-\{h.name}-\{sw.step}",
        tooltip="\{h.name} \{sw.step} · \{sw.hex.to_upper()} — click for details",
        class="rounded-lg p-2 min-h-[72px] flex flex-col items-stretch justify-between border border-border-soft text-left hover:opacity-90 min-w-0 bg-[\{sw.hex}] text-[\{sw.on_hex}]\{ring_cls}",
        [
          @UiNative.box(
            class="flex flex-row justify-between items-center gap-1 text-[11px] font-bold",
            [
              @UiNative.label(sw.step, class="text-current"),
              @UiNative.label(sc_fixed(sw.wcag, 1), class="text-current"),
            ],
          ),
          @UiNative.box(class="text-[9.5px] font-mono leading-tight", [
            @UiNative.label(sw.hex.to_upper(), class="text-current"),
            @UiNative.paragraph(
              "L* \{sw.lab_l.round().to_int()} · Lc \{sw.apca.abs().round().to_int()}",
            ),
          ]),
        ],
      ),
    )
  }
  let cols_cls = if narrow { "grid-cols-5" } else { "grid-cols-10" }
  @UiNative.box(
    key="hue-row-\{h.name}",
    class="flex flex-row items-stretch gap-1.5",
    [
      @UiNative.box(
        class="w-[84px] shrink-0 flex flex-col justify-center text-xs font-bold min-w-0",
        [
          @UiNative.label(h.name, class="truncate"),
          @UiNative.label(
            h.seed_hex.to_upper(),
            class="text-[10px] font-mono font-normal text-muted-foreground truncate",
          ),
        ],
      ),
      @UiNative.box(class="flex-1 grid \{cols_cls} gap-1.5", chips),
    ],
  )
}

///|
fn render_scales_tab(
  ctx : @Ui.ViewCtx[ScalesTabProps],
  m : StudioModel,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let snap = m.snapshot
  let narrow = m.viewport_w < 900.0
  let grid_rows : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
    ctx.child_on(
      scales_hue_header_comp,
      { snapshot: snap, narrow, },
      on_emit=forward_msg,
      key="hue-row-header",
    ),
  ]
  for h in snap.hues {
    let selected_step : String? = match m.selected_swatch {
      Some((sh, ssw)) if sh == h.name => Some(ssw.step)
      _ => None
    }
    grid_rows.push(
      ctx.child_on(
        scales_hue_row_comp,
        { hue: h, selected_step, narrow, },
        on_emit=forward_msg,
        key="hue-row-\{h.name}",
      ),
    )
  }

  let section2_children : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
    ctx.child_on(
      scales_sec2_head_comp,
      (),
      on_emit=forward_msg,
      key="scales-sec2-head",
    ),
    @UiNative.box(key="scales-sec2-grid", class="w-full min-w-0", [
      @UiNative.box(class="flex flex-col gap-2 w-full min-w-0", grid_rows),
    ]),
  ]
  // The Web opens its inspector drawer on click; natively the inspector is inline.
  match m.selected_swatch {
    Some((hue_name, sw)) =>
      section2_children.push(
        render_swatch_inspector(
          ctx,
          m.dispatch_ref,
          hue_name,
          sw,
          snap.surface_hex,
        ),
      )
    None => ()
  }

  @UiNative.box(
    class="relative flex flex-col gap-6 shrink-0",
    testid="tab-content-scales",
    [
      // Section 1
      ctx.child_on(
        scales_sec1_comp,
        {
          snapshot: snap,
          chart_hidden_hues: m.chart_hidden_hues,
          viewport_w: m.viewport_w,
        },
        on_emit=forward_msg,
        key="scales-sec1",
      ),
      // Section 2
      @UiNative.box(
        key="scales-sec2",
        class="p-5 rounded-xl bg-card border border-border flex flex-col gap-4",
        section2_children,
      ),
      // Sections 3 & 4
      @UiNative.box(
        key="scales-sec34",
        class="grid grid-cols-1 xl:grid-cols-12 gap-6",
        [
          ctx.child_on(
            scales_matrix_comp,
            { model: m, },
            on_emit=forward_msg,
            key="scales-sec3",
          ),
          ctx.child_on(
            scales_preview_comp,
            { model: m, },
            on_emit=forward_msg,
            key="scales-sec4",
          ),
        ],
      ),
      // Section 5
      ctx.child_on(
        scales_tokens_comp,
        { model: m, },
        on_emit=forward_msg,
        key="scales-sec5",
      ),
      // Sections 6 & 7
      @UiNative.box(
        key="scales-sec67",
        class="grid grid-cols-1 xl:grid-cols-2 gap-6",
        [
          ctx.child_on(
            scales_audit_comp,
            { model: m, },
            on_emit=forward_msg,
            key="scales-sec6",
          ),
          ctx.child_on(
            scales_export_comp,
            { model: m, },
            on_emit=forward_msg,
            key="scales-sec7",
          ),
        ],
      ),
    ],
  )
}
