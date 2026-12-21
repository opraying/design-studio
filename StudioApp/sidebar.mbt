///|
/// Left Inspector Rail: a 1:1 port of the `ColorStudio/index.html` <aside>
/// (lines 53-382 plus the JS-rendered dynamic rows), expressed with
/// plain `@UiNative` primitives carrying the Web's Tailwind class strings.

///|
/// JS-like `String(number)` for short decimals (`4` -> "4", `4.5` -> "4.5").
fn sb_num(x : Double) -> String {
  let r = (x * 100.0).round() / 100.0
  if r == r.round() {
    r.to_int().to_string()
  } else {
    r.to_string()
  }
}

///|
/// JS-like `Number.toFixed(digits)`.
fn sb_fixed(x : Double, digits : Int32) -> String {
  js_to_fixed(x, digits)
}

///|
/// Web `<button class="...">text</button>`: a pressable box with centered text.
fn sb_button(
  text : String,
  on_press : StudioMsg,
  box_class : String,
  text_class : String,
  testid? : String,
  key? : String,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.row_button(
    on_press~,
    testid?,
    key?,
    class="\{box_class} flex flex-row items-center justify-center",
    [@UiNative.label(text, class=text_class)],
  )
}

///|
/// Web `<span class="px-2 py-0.5 rounded-full ...">text</span>` pill.
fn sb_pill(
  text : String,
  box_class : String,
  text_class : String,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(class="\{box_class} flex flex-row items-center", [
    @UiNative.label(text, class=text_class),
  ])
}

///|
/// Web eyebrow: `text-[10.5px] font-semibold uppercase tracking-wider`.
fn sb_eyebrow(text : String) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.label(
    text,
    class="text-[10.5px] font-semibold uppercase tracking-wider text-muted-foreground",
  )
}

///|
/// Web `<input type="color" class="w-6 h-6 shrink-0">` (UA sheet: 1px border, 6px radius, swatch fill).
fn sb_color_well(hex : String) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(
    class="w-6 h-6 shrink-0 rounded-[6px] border border-border bg-[\{hex}]",
    [],
  )
}

///|
/// Web `<select class="...">`: the UA menulist look (selected label + chevron) is drawn with the
/// Web classes and a transparent native menu button on top provides the popup.
fn sb_select(
  items : Array[(String, String)],
  value : String,
  class : String,
  text_class : String,
  on_select : (String) -> StudioMsg,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let mut title = ""
  for it in items {
    if it.0 == value {
      title = it.1
    }
  }
  if title.is_empty() {
    let short = if value.length() > 32 {
      value.clamped_view(end=32).to_owned()
    } else {
      value
    }
    title = "Custom: \{short}"
  }
  @UiNative.box(
    class="relative flex flex-row items-center justify-between gap-1 \{class}",
    [
      @UiNative.label(title, class="pl-1 min-w-0 truncate \{text_class}"),
      @UiNative.label(
        "›",
        class="shrink-0 text-sm leading-none rotate-90 text-foreground",
      ),
      @UiNative.menu_button(
        title,
        items,
        on_select~,
        class="absolute inset-0 opacity-0",
      ),
    ],
  )
}

///|
/// Web `<label class="flex flex-col gap-1 text-xs font-medium text-foreground">Title<select/></label>`.
fn sb_select_field(
  title : String,
  items : Array[(String, String)],
  value : String,
  on_select : (String) -> StudioMsg,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(class="flex flex-col gap-1", [
    @UiNative.label(title, class="text-xs font-medium text-foreground"),
    sb_select(
      items, value, "px-2 py-1.5 rounded-lg bg-control border border-border", "text-[11px] font-medium text-foreground",
      on_select,
    ),
  ])
}

///|
/// Web `<input type="range">` (UA sheet: 16px tall, 2px margin, `accent-color: primary`).
fn[PProps] sb_range(
  ctx : @Ui.ViewCtx[PProps],
  dispatch_ref : Ref[(StudioMsg) -> Unit],
  value : Double,
  min : Double,
  max : Double,
  step : Double,
  label : String,
  on_change? : (Double) -> StudioMsg,
  disabled~ : Bool = false,
  testid? : String,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let _ = step
  // The model value is bound (spec v11 §0.3): a change goes through update.
  @UiKitComponents.slider(
    ctx,
    value?=on_change.map(fn(f) {
      @Ui.Bind::of(value, fn(v) { (dispatch_ref.val)(f(v)) })
    }),
    initial=value,
    min~,
    max~,
    disabled~,
    label~,
    testid?,
    class="h-4 my-0.5",
  )
}

///|
/// Web slider row. `ctl=false` is the static markup (`flex items-center justify-between text-xs`),
/// `ctl=true` is the JS `CTLS` template (`UI.sliderRow` / `UI.sliderHead` / `UI.sliderRight`).
/// `auto=Some(true)` shows the muted "auto · N" readout, `Some(false)` shows the "auto" reset chip.
fn sb_slider_row(
  label : String,
  value_text : String,
  slider : @Ui.ViewNode[StudioMsg, @Ui.NoEnv],
  ctl~ : Bool = false,
  auto? : Bool,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let value_class = match auto {
    Some(true) => "font-mono text-[11px] leading-4 text-muted-foreground"
    _ => "font-mono text-[11px] leading-4 font-bold text-text-accent"
  }
  let head = if ctl {
    let right : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
    if auto is Some(false) {
      right.push(
        sb_pill(
          "auto", "px-1.5 py-0.5 rounded-md bg-secondary border border-border hover:bg-hover",
          "text-[10px] leading-4 font-semibold text-secondary-foreground",
        ),
      )
    }
    right.push(@UiNative.label(value_text, class=value_class))
    @UiNative.box(class="flex flex-row items-center justify-between gap-2", [
      @UiNative.label(
        label,
        class="text-xs font-medium text-foreground truncate",
      ),
      @UiNative.box(class="flex flex-row items-center gap-1.5 shrink-0", right),
    ])
  } else {
    @UiNative.box(class="flex flex-row items-center justify-between", [
      @UiNative.label(label, class="text-xs font-medium text-foreground"),
      @UiNative.label(value_text, class=value_class),
    ])
  }
  @UiNative.box(class="flex flex-col gap-1", [head, slider])
}

///|
/// Web segmented control: `grid grid-cols-N gap-* p-1 rounded-lg bg-elevated border border-border-soft`
/// with `UI.modeOn/modeOff` or `UI.segOn/segOff` buttons.
fn sb_segmented(
  items : Array[(String, String)],
  active : String,
  wrap_class : String,
  item_class : String,
  text_class : String,
  on_select : (String) -> StudioMsg,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let nodes : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for it in items {
    let on = it.0 == active
    nodes.push(
      sb_button(
        it.1,
        on_select(it.0),
        if on {
          "\{item_class} rounded-md border-0 bg-primary shadow-sm"
        } else {
          "\{item_class} rounded-md border-0 bg-transparent"
        },
        if on {
          "\{text_class} font-semibold text-primary-foreground"
        } else {
          "\{text_class} font-semibold text-muted-foreground"
        },
        key="seg-\{it.0}",
      ),
    )
  }
  @UiNative.box(class=wrap_class, nodes)
}

///|
/// Web `<section data-group data-acc>` accordion card: header button (icon chip, title,
/// right-side summary, chevron) and, when open, the `px-3 pb-3 pt-0.5 flex flex-col gap-2.5` body.
fn sb_group(
  id : String,
  icon : String,
  title : String,
  summary : String,
  summary_class : String,
  open : Bool,
  body : () -> Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]],
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let children : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
    @UiNative.row_button(
      on_press=ToggleSection(id),
      key="grp-hdr-\{id}",
      testid="section-\{id}",
      class="w-full flex flex-row items-center justify-between gap-2 px-3 py-2.5 rounded-xl bg-transparent border-0 text-left hover:bg-hover",
      [
        @UiNative.box(class="flex flex-row items-center gap-2 shrink-0", [
          @UiNative.box(
            class="w-5 h-5 rounded-md bg-accent flex flex-row items-center justify-center shrink-0",
            [@UiNative.label(icon, class="text-[11px] text-text-accent")],
          ),
          @UiNative.label(
            title,
            class="text-xs font-semibold tracking-tight text-card-foreground whitespace-nowrap",
          ),
        ]),
        @UiNative.box(
          class="flex flex-row items-center justify-end gap-1.5 flex-1 min-w-0",
          [
            @UiNative.label(
              summary,
              class="\{summary_class} truncate min-w-0 text-right",
            ),
            @UiNative.label(
              "›",
              class=if open {
                "text-muted-foreground text-sm leading-none transition-transform duration-150 rotate-90 shrink-0"
              } else {
                "text-muted-foreground text-sm leading-none transition-transform duration-150 shrink-0"
              },
            ),
          ],
        ),
      ],
    ),
  ]
  if open {
    children.push(
      @UiNative.with_presence(
        @UiNative.box(
          key="grp-body-\{id}",
          class="px-3 pb-3 pt-0.5 flex flex-col gap-2.5",
          body(),
        ),
        enter=Fade,
        exit=Fade,
        transition=@UiNative.anim_timing(duration_ms=160.0, easing=EaseOut),
      ),
    )
  }
  @UiNative.box(
    class="flex flex-col rounded-xl border border-border-soft bg-card shadow-xs overflow-hidden",
    key="group-\{id}",
    children,
  )
}

///|
/// Web `UI.presetSwatches`: overlapping 12px dot cluster.
fn sb_swatch_cluster(
  swatches : Array[String],
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let dots : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for hex in swatches {
    dots.push(
      @UiNative.box(
        class="w-3 h-3 rounded-full border border-border-soft bg-[\{hex}]",
        [],
      ),
    )
  }
  @UiNative.box(class="flex flex-row items-center -space-x-1 shrink-0", dots)
}

///|
fn sb_config_surface_hex(c : @StudioCore.StudioConfig) -> String {
  if c.is_dark {
    c.dark_surface.to_hex().to_lower()
  } else {
    c.light_surface.to_hex().to_lower()
  }
}

///|
fn sb_config_ink_hex(c : @StudioCore.StudioConfig) -> String {
  if c.is_dark {
    c.dark_ink.to_hex().to_lower()
  } else {
    c.light_ink.to_hex().to_lower()
  }
}

///|
/// Web `#presets-style`: Signature Styles cards (`UI.presetStyle`).
fn sb_signature_presets(
  presets : Array[@StudioCore.StudioPreset],
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let cards : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for p in presets {
    if p.category != "Signature Styles" {
      continue
    }
    let c = p.config
    cards.push(
      @UiNative.row_button(
        on_press=SelectPreset(p.id),
        testid="preset-\{p.id}",
        key="preset-\{p.id}",
        class="w-full flex flex-col items-stretch gap-1 px-2.5 py-2 rounded-lg text-left border border-border bg-elevated text-foreground hover:bg-hover hover:border-primary",
        [
          @UiNative.box(
            class="flex flex-row items-center justify-between gap-2 min-w-0",
            [
              @UiNative.label(
                p.name,
                class="text-xs font-bold tracking-tight truncate text-foreground",
              ),
              sb_swatch_cluster([
                sb_config_surface_hex(c),
                c.accent.to_hex().to_lower(),
                c.info.to_hex().to_lower(),
                c.warning.to_hex().to_lower(),
                c.success.to_hex().to_lower(),
              ]),
            ],
          ),
          @UiNative.label(
            p.tagline,
            class="text-[10px] font-mono text-muted-foreground truncate",
          ),
        ],
      ),
    )
  }
  @UiNative.box(class="flex flex-col gap-1.5", cards)
}

///|
/// Web `#presets-holt`: HOLT Families chips (`UI.presetHolt`), 2-col grid.
fn sb_holt_presets(
  presets : Array[@StudioCore.StudioPreset],
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let chips : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for p in presets {
    if p.category != "HOLT Families" {
      continue
    }
    let c = p.config
    chips.push(
      @UiNative.row_button(
        on_press=SelectPreset(p.id),
        testid="preset-\{p.id}",
        key="preset-\{p.id}",
        class="flex flex-row items-center gap-1.5 px-2 py-1.5 rounded-lg border border-border bg-card text-foreground text-left hover:bg-hover min-w-0 active:scale-[0.97]",
        [
          sb_swatch_cluster([
            sb_config_surface_hex(c),
            c.accent.to_hex().to_lower(),
            sb_config_ink_hex(c),
          ]),
          @UiNative.label(
            p.name,
            class="truncate text-[11.5px] font-medium text-foreground",
          ),
        ],
      ),
    )
  }
  @UiNative.box(class="grid grid-cols-2 gap-1.5", chips)
}

///|
/// Web `#presets`: Studio Presets chips (`UI.preset` + `UI.dot`), 2-col grid.
fn sb_studio_presets(
  presets : Array[@StudioCore.StudioPreset],
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let chips : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for p in presets {
    if p.category != "Studio Presets" {
      continue
    }
    chips.push(
      @UiNative.row_button(
        on_press=SelectPreset(p.id),
        testid="preset-\{p.id}",
        key="preset-\{p.id}",
        class="flex flex-row items-center gap-1.5 px-2.5 py-1.5 rounded-lg border border-border bg-card text-foreground text-left hover:bg-hover min-w-0",
        [
          @UiNative.box(
            class="w-2.5 h-2.5 rounded-full shrink-0 border border-border-soft bg-[\{p.accent_hex}]",
            [],
          ),
          @UiNative.label(
            p.name,
            class="truncate text-[11.5px] font-medium text-foreground",
          ),
        ],
      ),
    )
  }
  @UiNative.box(class="grid grid-cols-2 gap-1.5", chips)
}

///|
/// Web `UI.hexOk` text input (inherits the row's `text-xs` 16px line height).
let sb_hex_class : String = "w-[78px] px-1.5 py-0.5 rounded-md bg-control text-foreground border border-border font-mono text-[11px] leading-4 outline-none focus:ring-2 focus:ring-ring"

///|
/// Web `seedRow(key, label)` (`UI.seedRow`).
fn sb_seed_row(
  role : String,
  label : String,
  hex : String,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(
    key="seed-row-\{role}",
    class="flex flex-row items-center justify-between gap-2 px-2.5 py-1.5 rounded-lg bg-card border border-border",
    [
      @UiNative.label(
        label,
        class="text-xs font-medium text-foreground truncate",
      ),
      @UiNative.box(class="flex flex-row items-center gap-1.5 shrink-0", [
        @UiNative.text_field(
          value=hex,
          on_edit=fn(v) { SetSeedHex(role, v) },
          class=sb_hex_class,
          testid="seed-\{role}",
        ),
        sb_color_well(hex),
      ]),
    ],
  )
}

///|
/// Web `#holt-slots` row (`UI.holtRow` / `UI.holtRowPinned`, `UI.pinOn` / `UI.pinOff`).
fn sb_holt_row(
  slot : String,
  hex : String,
  pinned : Bool,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(
    key="holt-\{slot}",
    class=if pinned {
      "flex flex-row items-center gap-2 pl-1.5 pr-1 py-1 rounded-lg bg-accent border border-primary min-w-0"
    } else {
      "flex flex-row items-center gap-2 pl-1.5 pr-1 py-1 rounded-lg bg-card border border-border-soft min-w-0"
    },
    [
      sb_color_well(hex),
      @UiNative.label(
        slot,
        class="flex-1 min-w-0 truncate font-mono text-[11px] leading-4 text-foreground",
      ),
      @UiNative.text_field(
        value=hex,
        on_edit=fn(v) { PinPaletteSlot(slot, v) },
        class=sb_hex_class,
        testid="palette-slot-\{slot}",
      ),
      if pinned {
        sb_button(
          "◆",
          UnpinPaletteSlot(slot),
          "w-6 h-6 rounded-md border-0 bg-primary shrink-0",
          "text-[10px] leading-4 font-bold text-primary-foreground",
          testid="palette-pin-\{slot}",
        )
      } else {
        sb_button(
          "◇",
          PinPaletteSlot(slot, hex),
          "w-6 h-6 rounded-md border-0 bg-transparent hover:bg-hover shrink-0",
          "text-[10px] leading-4 font-bold text-muted-foreground",
          testid="palette-pin-\{slot}",
        )
      },
    ],
  )
}

///|
/// Web `renderSaved()` rows (`UI.savedRow` / `UI.savedRowActive`) or the empty note.
fn sb_saved_list(m : StudioModel) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let rows : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  if m.saved_themes.is_empty() {
    rows.push(
      @UiNative.paragraph(
        "No saved themes yet. “Save” keeps this theme in your browser library.",
        key="saved-empty",
        class="text-[11px] text-muted-foreground px-1 leading-snug",
      ),
    )
  } else {
    for e in m.saved_themes {
      let active = !m.dirty && e.name == m.config.name
      // Web `renderSaved()` rename mode: input + confirm + cancel.
      if m.renaming is Some((rid, draft)) && rid == e.id {
        rows.push(
          @UiNative.box(
            key="saved-\{e.id}",
            class="flex flex-row items-center gap-1.5 px-2 py-1 rounded-lg border border-primary bg-accent min-w-0",
            [
              @UiNative.text_field(
                value=draft,
                on_edit=fn(v) { EditRename(v) },
                on_submit=fn(_v) { CommitRename },
                class="flex-1 min-w-0 px-1.5 py-0.5 rounded-md bg-control text-foreground border border-border text-xs",
                testid="rename-input-\{e.id}",
              ),
              sb_button(
                "✓",
                CommitRename,
                "w-6 h-6 rounded-md bg-transparent border-0 hover:bg-hover shrink-0",
                "text-[11px] text-muted-foreground",
                testid="rename-ok-\{e.id}",
              ),
              sb_button(
                "↺",
                CancelRename,
                "w-6 h-6 rounded-md bg-transparent border-0 hover:bg-hover shrink-0",
                "text-[11px] text-muted-foreground",
                testid="rename-cancel-\{e.id}",
              ),
            ],
          ),
        )
        continue
      }
      rows.push(
        @UiNative.box(
          key="saved-\{e.id}",
          class=if active {
            "flex flex-row items-center gap-1.5 px-2 py-1 rounded-lg border border-primary bg-accent min-w-0"
          } else {
            "flex flex-row items-center gap-1.5 px-2 py-1 rounded-lg border border-border-soft bg-card min-w-0"
          },
          [
            @UiNative.box(
              class="w-2.5 h-2.5 rounded-full shrink-0 border border-border-soft bg-[\{e.config.accent.to_hex()}]",
              [],
            ),
            @UiNative.row_button(
              on_press=LoadSavedTheme(e.id),
              testid="load-saved-\{e.id}",
              class="flex-1 min-w-0 flex flex-row items-center bg-transparent border-0 p-0",
              [
                @UiNative.label(
                  e.name,
                  class=if active {
                    "truncate text-xs font-semibold text-accent-foreground"
                  } else {
                    "truncate text-xs font-semibold text-foreground"
                  },
                ),
              ],
            ),
            @UiNative.label(
              if e.config.is_dark {
                "dark"
              } else {
                "light"
              },
              class="text-[10px] font-mono text-muted-foreground shrink-0",
            ),
            sb_button(
              "✎",
              StartRename(e.id),
              "w-6 h-6 rounded-md bg-transparent border-0 hover:bg-hover shrink-0",
              "text-[11px] text-muted-foreground",
              testid="rename-saved-\{e.id}",
            ),
            sb_button(
              "✕",
              DeleteSavedTheme(e.id),
              "w-6 h-6 rounded-md bg-transparent border-0 hover:bg-destructive-soft shrink-0",
              "text-[11px] text-muted-foreground",
              testid="delete-saved-\{e.id}",
            ),
          ],
        ),
      )
    }
  }
  @UiNative.box(class="flex flex-col gap-1", rows)
}

///|
/// `e^x` by range reduction + Taylor series (the package does not import `@math`).
fn sb_exp(x : Double) -> Double {
  if x < -700.0 {
    return 0.0
  }
  let mut k = 0
  let mut r = x
  while r.abs() > 0.5 {
    r = r / 2.0
    k += 1
  }
  let mut term = 1.0
  let mut sum = 1.0
  for i in 1..<16 {
    term = term * r / i.to_double()
    sum += term
  }
  for _ in 0..<k {
    sum = sum * sum
  }
  sum
}

///|
fn sb_sin(x : Double) -> Double {
  let two_pi = 6.283185307179586
  let mut r = x - (x / two_pi).floor() * two_pi
  if r > 3.141592653589793 {
    r = r - two_pi
  }
  let mut term = r
  let mut sum = r
  for i in 1..<12 {
    term = -term * r * r / ((2 * i).to_double() * (2 * i + 1).to_double())
    sum += term
  }
  sum
}

///|
fn sb_cos(x : Double) -> Double {
  sb_sin(x + 1.5707963267948966)
}

///|
/// Step response of the damped spring `(k, d, m)` at time `t` seconds (target 1.0).
fn sb_spring_at(k : Double, d : Double, mass : Double, t : Double) -> Double {
  let w0 = (k / mass).sqrt()
  let zeta = d / (2.0 * (k * mass).sqrt())
  if zeta < 0.999 {
    let wd = w0 * (1.0 - zeta * zeta).sqrt()
    let env = sb_exp(-zeta * w0 * t)
    1.0 - env * (sb_cos(wd * t) + zeta * w0 / wd * sb_sin(wd * t))
  } else if zeta > 1.001 {
    let s = w0 * (zeta * zeta - 1.0).sqrt()
    let r1 = -zeta * w0 + s
    let r2 = -zeta * w0 - s
    1.0 - (r2 * sb_exp(r1 * t) - r1 * sb_exp(r2 * t)) / (r2 - r1)
  } else {
    1.0 - sb_exp(-w0 * t) * (1.0 + w0 * t)
  }
}

///|
/// Settle time in ms: the decay envelope drops below 0.1% of the step.
fn sb_spring_settle_ms(k : Double, d : Double, mass : Double) -> Int32 {
  let w0 = (k / mass).sqrt()
  let zeta = d / (2.0 * (k * mass).sqrt())
  let rate = if zeta > 1.001 {
    zeta * w0 - w0 * (zeta * zeta - 1.0).sqrt()
  } else {
    zeta * w0
  }
  if rate <= 0.0 {
    return 0
  }
  (6.907755 / rate * 1000.0).round().to_int()
}

///|
/// Web `#spring-mini` SVG (`springSvg(s, 300, 96, 12)`) rendered on a single
/// `UiCanvas` (`HDB1`) view (`sidebar-spring-canvas`) plus the 3 captions.
fn sb_spring_plot(
  k : Double,
  d : Double,
  mass : Double,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let settle = sb_spring_settle_ms(k, d, mass)
  let n = 60
  let mut hi = 1.2
  let mut lo = 0.0
  for i in 0..<n {
    let t = settle.to_double() / 1000.0 * i.to_double() / (n - 1).to_double()
    let y = sb_spring_at(k, d, mass, t)
    hi = hi.max(y)
    lo = lo.min(y)
  }
  hi = hi + 0.05
  lo = lo - 0.03
  let sc = 289.0 / 300.0
  let oy = (96.0 - 96.0 * sc) / 2.0
  let py_target = oy + (96.0 - 12.0 - 72.0 * (1.0 - lo) / (hi - lo)) * sc
  let nodes : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
    @UiNative.with_class(
      @UiNative.canvas_view(
        key=SIDEBAR_SPRING_CANVAS_TESTID,
        testid=SIDEBAR_SPRING_CANVAS_TESTID,
      ),
      "absolute inset-0 w-full h-full",
    ),
    @UiNative.label(
      "target",
      key="sb-spring-target",
      class="absolute right-[4%] top-[\{sb_fixed((py_target - 16.0).max(2.0), 1)}px] text-[10px] text-foreground opacity-60",
    ),
    @UiNative.label(
      "0ms",
      key="sb-spring-0ms",
      class="absolute left-[4%] bottom-0 text-[10px] text-foreground opacity-60",
    ),
    @UiNative.label(
      "\{settle}ms",
      key="sb-spring-settle",
      class="absolute right-[4%] bottom-0 text-[10px] text-foreground opacity-60",
    ),
  ]
  @UiNative.box(
    class="relative w-full h-24 rounded-lg bg-elevated border border-border-soft overflow-hidden",
    nodes,
  )
}

///|
fn render_sidebar_status_pills(
  sheet_rules : Int32,
  sheet_bytes : Int32,
  compute_ms : Double,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(class="flex flex-row flex-wrap gap-1.5", [
    sb_pill(
      if sheet_rules > 0 {
        "TailwindSheet: \{sheet_rules} rules · \{sb_fixed(sheet_bytes.to_double() / 1024.0, 1)} KB"
      } else {
        "TailwindSheet: compiling…"
      },
      "px-2 py-0.5 rounded-full bg-accent border border-border",
      "text-[11px] font-semibold text-text-accent",
    ),
    sb_pill(
      "0 missed", "px-2 py-0.5 rounded-full bg-success-soft border border-success",
      "text-[11px] font-bold text-foreground",
    ),
    sb_pill(
      "compute \{sb_fixed(compute_ms, 1)} ms",
      "px-2 py-0.5 rounded-full bg-elevated border border-border-soft",
      "text-[11px] font-mono text-muted-foreground",
    ),
  ])
}

///|
fn render_sidebar_body(
  ctx : @Ui.ViewCtx[SidebarProps],
  m : StudioModel,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let cfg = m.config
  let shape = cfg.shape
  let sec_open = fn(k : String) -> Bool {
    m.open_sections.get(k).unwrap_or(false)
  }
  let mode_key = if cfg.is_dark { "dark" } else { "light" }
  let target_active = match cfg.target {
    @TailwindTokens.ContrastTarget::Soft => "soft"
    @TailwindTokens.ContrastTarget::Standard => "aa"
    @TailwindTokens.ContrastTarget::High => "aaa"
  }
  let target_desc = match cfg.target {
    @TailwindTokens.ContrastTarget::Soft => "Soft · text 3:1"
    @TailwindTokens.ContrastTarget::Standard => "AA · text 4.5:1"
    @TailwindTokens.ContrastTarget::High => "AAA · text 7:1"
  }
  let mono_chip = "text-[10px] font-mono text-muted-foreground"
  let block_class = "px-2.5 py-2 rounded-lg bg-card border border-border flex flex-col gap-1.5"
  let secondary_btn = "rounded-lg bg-secondary border border-border hover:bg-hover"

  // ───────── Theme ─────────
  let theme_group = sb_group(
    "theme",
    "✦",
    "Theme",
    "Autosave ready",
    "text-[10px] text-muted-foreground",
    sec_open("theme"),
    fn() {
      [
        @UiNative.text_field(
          // Web names a freshly applied signature style "<label> · <name>".
          value=match @StudioCore.find_preset_config(m.active_preset_id) {
            Some(p) if p.name == cfg.name =>
              hero_display_title(m.active_preset_id, cfg.name)
            _ => cfg.name
          },
          on_edit=fn(v) { SetThemeName(v) },
          class="w-full px-2.5 py-1.5 rounded-lg bg-control text-foreground border border-border text-xs font-semibold outline-none focus:ring-2 focus:ring-ring",
          testid="theme-name-input",
        ),
        @UiNative.box(class="grid grid-cols-3 gap-1.5", [
          sb_button(
            "Save",
            SaveTheme,
            "px-2 py-1.5 rounded-lg bg-primary border-0 hover:opacity-90 active:scale-[0.97]",
            "text-[11px] font-semibold text-primary-foreground",
            testid="sidebar-save-btn",
          ),
          sb_button(
            "Save copy",
            SaveThemeCopy,
            "px-2 py-1.5 \{secondary_btn} active:scale-[0.97]",
            "text-[11px] font-semibold text-secondary-foreground",
            testid="sidebar-save-copy-btn",
          ),
          sb_pill(
            "Share link",
            "px-2 py-1.5 \{secondary_btn} active:scale-[0.97] justify-center",
            "text-[11px] font-semibold text-secondary-foreground",
          ),
        ]),
        sb_saved_list(m),
      ]
    },
  )

  // ───────── Appearance & Solver ─────────
  let appearance_group = sb_group(
    "appearance",
    "☀",
    "Appearance & Solver",
    target_desc,
    mono_chip,
    sec_open("appearance"),
    fn() {
      [
        sb_segmented(
          [("light", "☀ Light"), ("dark", "☾ Dark")],
          mode_key,
          "grid grid-cols-2 gap-1.5 p-1 rounded-lg bg-elevated border border-border-soft",
          "px-2.5 py-1.5",
          "text-xs",
          fn(v) { SetPreviewDark(v == "dark") },
        ),
        @UiNative.row_button(
          on_press=ToggleWcagSolver,
          testid="wcag-solver-switch",
          class=if cfg.enforce_wcag {
            "w-full flex flex-row items-center justify-between px-3 py-2 rounded-lg border border-primary bg-primary text-primary-foreground"
          } else {
            "w-full flex flex-row items-center justify-between px-3 py-2 rounded-lg border border-warning bg-warning-soft text-foreground"
          },
          [
            @UiNative.label(
              "Stripe WCAG + APCA solver",
              class=if cfg.enforce_wcag {
                "text-xs font-semibold text-primary-foreground"
              } else {
                "text-xs font-semibold text-foreground"
              },
            ),
            @UiNative.label(
              if cfg.enforce_wcag {
                "ON"
              } else {
                "RAW"
              },
              class=if cfg.enforce_wcag {
                "font-mono text-[11px] leading-4 font-semibold text-primary-foreground"
              } else {
                "font-mono text-[11px] leading-4 font-semibold text-foreground"
              },
            ),
          ],
        ),
        @UiNative.box(class="flex flex-col gap-1", [
          @UiNative.label(
            "Contrast target",
            class="text-[11px] font-medium text-foreground",
          ),
          sb_segmented(
            [("soft", "Soft"), ("aa", "AA"), ("aaa", "AAA")],
            target_active,
            "grid grid-cols-3 gap-1 p-1 rounded-lg bg-elevated border border-border-soft",
            "px-2 py-1",
            "text-[11px]",
            fn(v) { SetContrastTarget(v) },
          ),
        ]),
      ]
    },
  )

  // ───────── Presets ─────────
  let presets_group = sb_group(
    "presets",
    "❖",
    "Presets",
    "HOLT · Stripe · Codex",
    "text-[10px] text-muted-foreground",
    sec_open("presets"),
    fn() {
      [
        ctx.child_on(
          sb_presets_body_comp,
          (),
          on_emit=forward_msg,
          key="presets-body",
        ),
      ]
    },
  )

  // ───────── Seeds ─────────
  let seeds_group = sb_group(
    "seeds",
    "●",
    "Seeds",
    "editing " +
    mode_key +
    (if shape.surface.name() == "tonal" {
      " · surface & ink follow Accent (HCT)"
    } else {
      ""
    }),
    mono_chip,
    sec_open("seeds"),
    fn() {
      [
        sb_eyebrow("Core (Codex)"),
        @UiNative.box(class="flex flex-col gap-1.5", [
          sb_seed_row("accent", "Accent", cfg.accent.to_hex().to_lower()),
          sb_seed_row("surface", "Surface", sb_config_surface_hex(cfg)),
          sb_seed_row("ink", "Ink", sb_config_ink_hex(cfg)),
        ]),
        @UiNative.box(class=block_class, [
          @UiNative.box(class="flex flex-row items-center justify-between", [
            @UiNative.label(
              "Surface contrast",
              class="text-xs font-medium text-foreground",
            ),
            @UiNative.label(
              sb_num(cfg.contrast.round()),
              class="font-mono text-[11px] leading-4 font-bold text-text-accent",
            ),
          ]),
          sb_range(
            ctx,
            m.dispatch_ref,
            cfg.contrast,
            0.0,
            100.0,
            1.0,
            "Surface contrast",
            on_change=fn(v) { SetSurfaceContrast(v) },
            testid="surface-contrast-slider",
          ),
          @UiNative.box(class="flex flex-row justify-between", [
            @UiNative.label(
              "Soft 0",
              class="text-[10px] text-muted-foreground font-mono",
            ),
            @UiNative.label(
              "Default 55",
              class="text-[10px] text-muted-foreground font-mono",
            ),
            @UiNative.label(
              "Crisp 100",
              class="text-[10px] text-muted-foreground font-mono",
            ),
          ]),
        ]),
        sb_eyebrow("Semantic"),
        @UiNative.box(class="flex flex-col gap-1.5", [
          sb_seed_row("success", "Success", cfg.success.to_hex().to_lower()),
          sb_seed_row("warning", "Warning", cfg.warning.to_hex().to_lower()),
          sb_seed_row("danger", "Danger", cfg.danger.to_hex().to_lower()),
          sb_seed_row("info", "Info", cfg.info.to_hex().to_lower()),
        ]),
      ]
    },
  )

  // ───────── HOLT Palette ─────────
  let pinned_count = cfg.pinned_slots.length()
  let holt_group = sb_group(
    "palette",
    "H",
    "HOLT Palette",
    if pinned_count > 0 {
      "\{pinned_count} pinned"
    } else {
      "auto"
    },
    mono_chip,
    sec_open("palette"),
    fn() {
      let holt_rows : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
      for slot in m.snapshot.semantic_slots {
        holt_rows.push(
          sb_holt_row(slot.0, slot.1, cfg.pinned_slots.get(slot.0) is Some(_)),
        )
      }
      [
        @UiNative.label(
          "HOLT's 12 SemanticPalette slots for the \{mode_key} appearance. Each slot follows the solver until you pin it.",
          class="text-[11px] text-muted-foreground leading-snug",
        ),
        @UiNative.box(class="flex flex-col gap-1", holt_rows),
        sb_button(
          "Unpin all — follow the solver",
          UnpinAllSlots,
          "w-full px-3 py-1.5 \{secondary_btn}",
          "text-[11px] font-semibold text-secondary-foreground",
          testid="unpin-all-slots-btn",
        ),
      ]
    },
  )

  // ───────── Shape & Elevation ─────────
  let shape_group = sb_group(
    "shape",
    "◰",
    "Shape & Elevation",
    sb_num(shape.spacing_unit) +
    "px · " +
    shape.radius_style.name() +
    (if shape.surface.name() == "soft" {
      ""
    } else {
      " · " + shape.surface.name()
    }),
    mono_chip,
    sec_open("shape"),
    fn() {
      let radii_rows : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
      for pair in [("control", "Control"), ("panel", "Panel"), ("card", "Card")] {
        let effective = shape.radii().get(pair.0).unwrap_or(0.0).min(40.0)
        let (shown, is_auto) = match cfg.radius_overrides.get(pair.0) {
          Some(v) => (v, false)
          None => (effective, true)
        }
        radii_rows.push(
          sb_slider_row(
            pair.1,
            if is_auto {
              "auto · \{sb_num(shown)}px"
            } else {
              "\{sb_num(shown)}px"
            },
            sb_range(
              ctx,
              m.dispatch_ref,
              shown,
              0.0,
              40.0,
              1.0,
              "\{pair.1} radius",
            ),
            ctl=true,
            auto=is_auto,
          ),
        )
      }
      let border_rows : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
      for label in ["Card", "Control"] {
        border_rows.push(
          sb_slider_row(
            label,
            "auto · \{sb_num(shape.border_width)}px",
            sb_range(
              ctx,
              m.dispatch_ref,
              shape.border_width,
              0.0,
              4.0,
              0.5,
              "\{label} border",
            ),
            ctl=true,
            auto=true,
          ),
        )
      }
      [
        sb_slider_row(
          "Spacing unit",
          "\{sb_num(shape.spacing_unit)}px",
          sb_range(
            ctx,
            m.dispatch_ref,
            shape.spacing_unit,
            2.0,
            8.0,
            0.5,
            "Spacing unit",
            on_change=fn(v) { SetSpacingUnit(v) },
          ),
        ),
        @UiNative.box(class="flex flex-col gap-1", [
          @UiNative.label(
            "Radius style",
            class="text-xs font-medium text-foreground",
          ),
          sb_segmented(
            [
              ("sharp", "Sharp"),
              ("default", "Default"),
              ("rounded", "Round"),
              ("pill", "Pill"),
            ],
            shape.radius_style.name(),
            "grid grid-cols-4 gap-1 p-1 rounded-lg bg-elevated border border-border-soft",
            "px-2 py-1",
            "text-[11px]",
            fn(v) { SetRadiusStyle(v) },
          ),
        ]),
        sb_slider_row(
          "Radius scale",
          "×\{sb_fixed(shape.radius_scale, 2)}",
          sb_range(
            ctx,
            m.dispatch_ref,
            shape.radius_scale,
            0.0,
            2.0,
            0.05,
            "Radius scale",
            on_change=fn(v) { SetRadiusScale(v) },
            testid="radius-scale-slider",
          ),
        ),
        sb_eyebrow("Radii overrides (px)"),
        @UiNative.box(class="flex flex-col gap-2", radii_rows),
        sb_select_field(
          "Corner curve",
          [
            ("circular", "Circular"),
            ("continuous", "Continuous (squircle · HOLT Apple)"),
            ("bevel", "Bevel (HOLT Synth)"),
            ("square", "Square (HOLT Terminal)"),
          ],
          shape.corner_curve.name(),
          fn(v) { SetCornerCurve(v) },
        ),
        sb_eyebrow("Border widths (px)"),
        sb_slider_row(
          "Default",
          "\{sb_num(shape.border_width)}px",
          sb_range(
            ctx,
            m.dispatch_ref,
            shape.border_width,
            0.0,
            4.0,
            0.5,
            "Border width",
            on_change=fn(v) { SetBorderWidth(v) },
          ),
        ),
        @UiNative.box(class="flex flex-col gap-2", border_rows),
        sb_slider_row(
          "Shadow strength",
          "×\{sb_fixed(shape.shadow_strength, 1)}",
          sb_range(
            ctx,
            m.dispatch_ref,
            shape.shadow_strength,
            0.0,
            3.0,
            0.1,
            "Shadow strength",
            on_change=fn(v) { SetShadowStrength(v) },
          ),
        ),
        sb_eyebrow("Surface style"),
        sb_select_field(
          "Elevation & press",
          [
            ("soft", "Soft — blurred ambient shadows"),
            ("tactile", "Tactile — solid push-down lip"),
            ("pixel", "Pixel — hard offset, two-tone"),
            ("tonal", "Tonal — HCT containers, state layers"),
            ("glass", "Glass — frosted, specular hairlines"),
            ("mica", "Mica — lifted layers, edge strokes"),
          ],
          shape.surface.name(),
          fn(v) { SetSurfaceStyle(v) },
        ),
        sb_select_field(
          "Canvas texture",
          [
            ("plain", "Plain"),
            ("halftone", "Halftone card stock"),
            ("scanlines", "CRT scanlines"),
            ("grid", "Neon grid"),
          ],
          shape.texture.name(),
          fn(v) { SetTexture(v) },
        ),
        @UiNative.box(class="flex flex-col gap-2", [
          sb_slider_row(
            "Edge depth",
            "\{sb_num(shape.depth)}px",
            sb_range(
              ctx,
              m.dispatch_ref,
              shape.depth,
              0.0,
              12.0,
              1.0,
              "Edge depth",
            ),
            ctl=true,
          ),
          sb_slider_row(
            "Texture strength",
            "×\{sb_fixed(shape.texture_strength, 1)}",
            sb_range(
              ctx,
              m.dispatch_ref,
              shape.texture_strength,
              0.0,
              3.0,
              0.1,
              "Texture strength",
            ),
            ctl=true,
          ),
        ]),
      ]
    },
  )

  // ───────── Typography ─────────
  let type_group = sb_group(
    "typography",
    "Aa",
    "Typography",
    "×\{sb_fixed(cfg.type_scale, 2)}",
    mono_chip,
    sec_open("typography"),
    fn() {
      [
        sb_select_field(
          "Sans / display font",
          [
            ("system-ui, -apple-system, sans-serif", "System UI"),
            (
              "Inter, \"Helvetica Neue\", Helvetica, Arial, sans-serif", "Inter / Helvetica",
            ),
            ("ui-rounded, \"SF Pro Rounded\", system-ui, sans-serif", "Rounded"),
            (
              "\"Avenir Next\", Avenir, \"Segoe UI\", sans-serif", "Humanist (Avenir)",
            ),
            ("ui-serif, Georgia, \"Times New Roman\", serif", "Serif (Georgia)"),
            ("ui-monospace, SFMono-Regular, Menlo, monospace", "Monospace"),
          ],
          shape.font_sans,
          fn(v) { SetFontSans(v) },
        ),
        sb_select_field(
          "Mono font",
          [
            ("ui-monospace, SFMono-Regular, monospace", "UI Monospace"),
            ("Menlo, Monaco, Consolas, monospace", "Menlo / Consolas"),
            (
              "\"JetBrains Mono\", \"Fira Code\", ui-monospace, monospace", "JetBrains / Fira",
            ),
            ("\"Courier New\", Courier, monospace", "Courier"),
          ],
          shape.font_mono,
          fn(v) { SetFontMono(v) },
        ),
        @UiNative.box(class="flex flex-col gap-2", [
          sb_slider_row(
            "Size scale",
            "×\{sb_fixed(cfg.type_scale, 2)}",
            sb_range(
              ctx,
              m.dispatch_ref,
              cfg.type_scale,
              0.75,
              1.5,
              0.01,
              "Size scale",
              on_change=fn(v) { SetTypeScale(v) },
            ),
            ctl=true,
          ),
          sb_slider_row(
            "Line-height scale",
            "×\{sb_fixed(cfg.type_leading, 2)}",
            sb_range(
              ctx,
              m.dispatch_ref,
              cfg.type_leading,
              0.8,
              1.4,
              0.01,
              "Line-height scale",
              on_change=fn(v) { SetTypeLeading(v) },
            ),
            ctl=true,
          ),
        ]),
        @UiNative.label(
          "base \{sb_num((16.0 * cfg.type_scale).round())}px / \{sb_num((24.0 * cfg.type_scale * cfg.type_leading).round())}px · 4xl \{sb_num((36.0 * cfg.type_scale).round())}px",
          class="text-[10.5px] font-mono text-muted-foreground leading-relaxed",
        ),
      ]
    },
  )

  // ───────── Motion ─────────
  let active_spring = active_spring_name(m)
  let motion_group = sb_group(
    "motion",
    "∿",
    "Motion",
    "\{sb_num(cfg.durations.get("normal").unwrap_or(250.0))}ms · \{active_spring}",
    mono_chip,
    sec_open("motion"),
    fn() {
      let (sp_k, sp_d, sp_m) = match cfg.springs.get(active_spring) {
        Some(s) => s
        None => cfg.springs.get("snappy").unwrap_or((320.0, 28.0, 0.9))
      }
      let duration_rows : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
      for k in ["fast", "normal", "slow", "curtain"] {
        let v = cfg.durations.get(k).unwrap_or(0.0)
        duration_rows.push(
          sb_slider_row(
            if k == "curtain" {
              "duration-curtain (stage wipe · 0 = off)"
            } else {
              "duration-\{k}"
            },
            "\{sb_num(v)}ms",
            sb_range(
              ctx,
              m.dispatch_ref,
              v,
              0.0,
              1000.0,
              10.0,
              "duration-\{k}",
              on_change=fn(x) { SetDuration(k, x) },
            ),
            ctl=true,
          ),
        )
      }
      let spring_chips : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
      for name in ["snappy", "bouncy", "gentle", "smooth", "interactive"] {
        let on = name == active_spring
        spring_chips.push(
          sb_button(
            name,
            SetSpringPreset(name),
            if on {
              "px-1.5 py-1 rounded-md border border-primary bg-primary min-w-0"
            } else {
              "px-1.5 py-1 rounded-md border border-border bg-secondary hover:bg-hover min-w-0"
            },
            if on {
              "text-[11px] font-semibold text-primary-foreground truncate"
            } else {
              "text-[11px] font-semibold text-secondary-foreground truncate"
            },
            key="spring-\{name}",
          ),
        )
      }
      let zeta = sp_d / (2.0 * (sp_k * sp_m).sqrt())
      let spring_kind = if zeta < 0.999 {
        "underdamped"
      } else if zeta > 1.001 {
        "overdamped"
      } else {
        "critical"
      }
      [
        sb_eyebrow("Durations (ms)"),
        @UiNative.box(class="flex flex-col gap-2", duration_rows),
        sb_eyebrow("Springs (stiffness · damping · mass)"),
        @UiNative.box(class="grid grid-cols-3 gap-1", spring_chips),
        sb_spring_plot(sp_k, sp_d, sp_m),
        @UiNative.box(class="flex flex-col gap-2", [
          sb_slider_row(
            "Stiffness",
            sb_num(sp_k),
            sb_range(
              ctx,
              m.dispatch_ref,
              sp_k,
              20.0,
              1000.0,
              1.0,
              "Stiffness",
              on_change=fn(v) { SetSpringParam(0, v) },
            ),
            ctl=true,
          ),
          sb_slider_row(
            "Damping",
            sb_num(sp_d),
            sb_range(ctx, m.dispatch_ref, sp_d, 1.0, 80.0, 0.5, "Damping", on_change=fn(
              v,
            ) {
              SetSpringParam(1, v)
            }),
            ctl=true,
          ),
          sb_slider_row(
            "Mass",
            sb_num(sp_m),
            sb_range(ctx, m.dispatch_ref, sp_m, 0.2, 5.0, 0.1, "Mass", on_change=fn(
              v,
            ) {
              SetSpringParam(2, v)
            }),
            ctl=true,
          ),
        ]),
        @UiNative.box(
          class="flex flex-row items-center justify-between gap-2",
          [
            @UiNative.label(
              "ζ \{sb_fixed(zeta, 2)} \{spring_kind} · \{sb_spring_settle_ms(sp_k, sp_d, sp_m)}ms",
              class="text-[10.5px] font-mono text-muted-foreground",
            ),
            sb_button(
              "Reset spring",
              SetSpringPreset(active_spring),
              "px-2 py-1 rounded-md bg-secondary border border-border hover:bg-hover shrink-0",
              "text-[10.5px] font-semibold text-secondary-foreground",
              testid="spring-reset-btn",
            ),
          ],
        ),
      ]
    },
  )

  // ───────── Color Vision ─────────
  let cvd_off = cfg.cvd_mode == "none"
  let cvd_chip = match cfg.cvd_mode {
    "none" => "normal"
    "protanopia" => "prot"
    "deuteranopia" => "deuter"
    "tritanopia" => "trit"
    "achromatopsia" => "achromat"
    other => other
  }
  let cvd_group = sb_group(
    "cvd",
    "◉",
    "Color Vision",
    cvd_chip,
    mono_chip,
    sec_open("cvd"),
    fn() {
      [
        sb_select(
          [
            ("none", "Normal vision (trichromat)"),
            ("protanopia", "Protan (red-weak)"),
            ("deuteranopia", "Deutan (green-weak)"),
            ("tritanopia", "Tritan (blue-weak)"),
            ("achromatopsia", "Achromatopsia (monochrome)"),
          ],
          cfg.cvd_mode,
          "w-full px-2.5 py-2 rounded-lg bg-card border border-border",
          "text-xs text-foreground",
          fn(v) { SetCvdMode(v) },
        ),
        @UiNative.box(
          class=if cvd_off { "\{block_class} opacity-50" } else { block_class },
          [
            @UiNative.box(class="flex flex-row items-center justify-between", [
              @UiNative.label(
                "Severity",
                class="text-xs font-medium text-foreground",
              ),
              @UiNative.label(
                "\{(cfg.cvd_severity * 100.0).round().to_int()}%",
                class="font-mono text-[11px] leading-4 font-bold text-text-accent",
              ),
            ]),
            sb_range(
              ctx,
              m.dispatch_ref,
              cfg.cvd_severity * 100.0,
              0.0,
              100.0,
              5.0,
              "Severity",
              on_change=fn(v) { SetCvdSeverity(v / 100.0) },
              disabled=cvd_off,
              testid="cvd-severity-slider",
            ),
          ],
        ),
      ]
    },
  )

  @UiNative.box(key="sb-body", class="flex flex-col gap-3", [
    theme_group,
    appearance_group,
    presets_group,
    seeds_group,
    holt_group,
    shape_group,
    type_group,
    motion_group,
    cvd_group,
    sb_button(
      "Reset to defaults",
      ResetDefaults,
      "w-full px-3 py-2 rounded-lg bg-transparent border border-border-soft hover:bg-hover",
      "text-[11px] font-semibold text-muted-foreground",
      testid="reset-defaults-btn",
    ),
  ])
}

///|
fn render_sidebar(
  ctx : @Ui.ViewCtx[SidebarProps],
  m : StudioModel,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let rail : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
    // Brand
    @UiNative.box(class="flex flex-col gap-2.5 px-1 pt-1 pb-2", [
      @UiNative.box(class="flex flex-row items-center gap-2.5", [
        @UiNative.box(
          class="w-7 h-7 rounded-lg bg-primary flex flex-row items-center justify-center shrink-0 shadow-sm",
          [
            @UiNative.label(
              "◐",
              class="text-sm font-bold text-primary-foreground",
            ),
          ],
        ),
        @UiNative.box(class="flex flex-col min-w-0", [
          @UiNative.label(
            "Color System Studio",
            class="text-sm font-bold tracking-tight leading-tight text-sidebar-foreground",
          ),
          @UiNative.label(
            "HOLT Design System Program",
            class="text-[10.5px] text-muted-foreground leading-tight truncate",
          ),
        ]),
        @UiNative.box(
          class="ml-auto px-1.5 py-0.5 rounded-md bg-elevated border border-border-soft flex flex-row items-center",
          [
            @UiNative.label(
              "v3",
              class="text-[10px] font-mono font-semibold text-muted-foreground",
            ),
          ],
        ),
      ]),
      @UiNative.box(class="flex flex-row flex-wrap items-baseline gap-x-1", [
        @UiNative.label(
          "Every value is recomputed by",
          class="text-[11.5px] text-muted-foreground leading-relaxed",
        ),
        @UiNative.label(
          "opraying/colors",
          class="text-[11.5px] font-mono font-semibold text-foreground leading-relaxed",
        ),
        @UiNative.label(
          "&",
          class="text-[11.5px] text-muted-foreground leading-relaxed",
        ),
        @UiNative.label(
          "opraying/tailwind",
          class="text-[11.5px] font-mono font-semibold text-foreground leading-relaxed",
        ),
        @UiNative.label(
          "(MoonBit → JS).",
          class="text-[11.5px] text-muted-foreground leading-relaxed",
        ),
      ]),
      ctx.child_on(
        sidebar_status_pills_comp,
        {
          sheet_rules: m.sheet_rules,
          sheet_bytes: m.sheet_bytes,
          compute_ms: m.compute_ms,
        },
        on_emit=forward_msg,
        key="sb-status-pills",
      ),
    ]),
    ctx.child_on(
      sidebar_body_comp,
      { model: m, },
      on_emit=forward_msg,
      key="sb-body",
    ),
  ]
  // `pt-12` (Web: `p-4`): 32pt of native-only clearance for the traffic lights
  // of the full-size-content window; the rest of the rail keeps the Web padding.
  let sb_w = if m.viewport_w < 900.0 { "w-[280px]" } else { "w-[348px]" }
  @UiNative.scroll(
    class="\{sb_w} shrink-0 h-full bg-sidebar text-sidebar-foreground border-r border-border p-4 pt-12 flex flex-col gap-3",
    key="studio-sidebar",
    testid="inspector-sidebar",
    rail,
  )
}
