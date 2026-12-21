///|
/// Tab 2 (`Components Gallery`): 1:1 port of `ColorStudio/index.html`
/// view 2. Every class string below is the
/// Web's Tailwind class string, with only the native flex-direction default made
/// explicit (`flex flex-row`) and Web-only mechanics (transitions, cursors,
/// data-attribute variants) resolved into model-driven conditionals.

///|
fn hero_display_title(preset_id : String, fallback : String) -> String {
  match preset_id {
    "joyful-tactile" => "Cartridge · " + fallback
    "vaporwave-pixel" => "Tokyo 90s · " + fallback
    "material-tonal" => "Material 3 · " + fallback
    "cupertino-glass" => "Apple HIG · " + fallback
    "fluent-mica" => "WinUI 3 · " + fallback
    _ => fallback
  }
}

///|
let gal_section_cls : String = "p-6 rounded-(--radius-card) bg-card [backdrop-filter:var(--surface-backdrop)] text-card-foreground border border-border shadow-(--shadow-card) flex flex-col gap-5 min-w-0"

///|
let gal_eyebrow_cls : String = "text-xs font-semibold uppercase tracking-widest text-text-accent"

///|
let gal_caption_cls : String = "text-xs font-semibold uppercase tracking-wider text-muted-foreground"

///|
let gal_field_cls : String = "w-full h-9 px-3 rounded-(--radius-control) bg-field text-foreground border border-input text-sm outline-none placeholder:text-muted-foreground shadow-(--shadow-field) focus:shadow-(--shadow-field-focus) focus:border-field-active"

///|
fn gal_t(text : String, cls : String) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.label(text, class=cls)
}

///|
fn gal_p(text : String, cls : String) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.paragraph(text, class=cls)
}

///|
/// Integer-looking doubles print without a fraction (`4`), others with up to 2 decimals.
fn gal_num(x : Double) -> String {
  if x == x.round() {
    x.to_int().to_string()
  } else {
    ((x * 100.0).round() / 100.0).to_string()
  }
}

///|
/// JS `toFixed(digits)` equivalent.
fn gal_fixed(x : Double, digits : Int32) -> String {
  js_to_fixed(x, digits)
}

///|
/// `$4,820.00` (en-US, 2 fraction digits) from integer cents.
fn gal_money(cents : Int32) -> String {
  let whole = (cents / 100).to_string()
  let frac = cents % 100
  let out = StringBuilder()
  out.write_char('$')
  let len = whole.length()
  let mut i = 0
  for ch in whole {
    if i > 0 && (len - i) % 3 == 0 {
      out.write_char(',')
    }
    out.write_char(ch)
    i = i + 1
  }
  out.write_char('.')
  if frac < 10 {
    out.write_char('0')
  }
  out.write_string(frac.to_string())
  out.to_string()
}

///|
fn gal_radius_text(
  ds : @TailwindTokens.DesignSystemSpec,
  key : String,
) -> String {
  let v = ds.resolve_number("radius-" + key).unwrap_or(0.0)
  if v >= 9999.0 {
    "full"
  } else {
    gal_num(v) + "px"
  }
}

///|
/// Inline rich text backed by native `@UiNative.rich_text`: mixed styled spans
/// inside a single `NSAttributedString` wrapping line box (zero word-soup boxes).
fn gal_rich(
  cls : String,
  runs : Array[(String, String)],
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.rich_text(
    runs.map(fn(r) { @UiNative.text_run(r.0, class=r.1) }),
    class=cls,
  )
}

///|
/// Web section header: eyebrow + `h2` + description (+ optional trailing summary chip).
fn gal_head(
  eyebrow : String,
  title : String,
  desc : Array[(String, String)],
  trailing : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]],
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let children : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
    @UiNative.box(class="min-w-0 flex flex-col gap-1", [
      gal_t(eyebrow, gal_eyebrow_cls),
      gal_t(title, "text-xl font-semibold tracking-tight font-display"),
      gal_rich("max-w-prose", desc),
    ]),
  ]
  for t in trailing {
    children.push(t)
  }
  @UiNative.box(
    class="flex flex-row flex-wrap items-start justify-between gap-3",
    children,
  )
}

///|
/// Web `UI.pvChip` summary pill.
fn gal_chip(text : String) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(
    class="inline-flex flex-row items-center h-7 px-3 rounded-full bg-panel border border-border-soft",
    [gal_t(text, "text-xs font-mono text-muted-foreground")],
  )
}

///|
/// Gallery button backed directly by `@UiKitComponents.button`.
fn[PProps] gal_btn(
  ctx : @Ui.ViewCtx[PProps],
  dispatch_ref : Ref[(StudioMsg) -> Unit],
  text : String,
  tone~ : String = "primary",
  size~ : String = "md",
  on_press? : StudioMsg,
  disabled~ : Bool = false,
  testid? : String,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiKitComponents.button(
    ctx,
    text,
    variant=tone,
    size~,
    disabled~,
    on_press?=on_press.map(fn(msg) { fn(_) { (dispatch_ref.val)(msg) } }),
    testid?,
  )
}

///|
/// Gallery solid badge backed directly by `@UiNative.badge`.
fn[PProps] gal_badge(
  ctx : @Ui.ViewCtx[PProps],
  text : String,
  tone : String,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.badge(ctx, label=text, tone~)
}

///|
/// Gallery soft status pill with leading dot backed directly by `@UiNative.badge`.
fn[PProps] gal_status(
  ctx : @Ui.ViewCtx[PProps],
  text : String,
  tone : String,
  extra~ : String = "",
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.badge(ctx, label=text, tone="\{tone}-soft", dot=true, class=extra)
}

///|
/// Web checkbox mark (`w-4 h-4 rounded-sm border border-input bg-field`, `data-chk` on/off).
fn gal_check_mark(checked : Bool) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  if checked {
    @UiNative.box(
      class="w-4 h-4 rounded-sm border border-primary bg-primary inline-flex flex-row items-center justify-center shrink-0",
      [
        gal_t(
          "✓", "text-[10px] leading-none font-bold text-primary-foreground max-h-full",
        ),
      ],
    )
  } else {
    @UiNative.box(
      class="w-4 h-4 rounded-sm border border-input bg-field inline-flex flex-row items-center justify-center shrink-0",
      [],
    )
  }
}

///|
fn gal_checkbox(
  label : String,
  checked : Bool,
  on_press : StudioMsg,
  testid? : String,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(
    class="inline-flex flex-row items-center gap-2.5 bg-transparent border-0 p-0 rounded-sm",
    on_press~,
    testid?,
    [gal_check_mark(checked), gal_t(label, "text-sm text-foreground text-left")],
  )
}

///|
fn gal_radio(
  label : String,
  checked : Bool,
  on_press : StudioMsg,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let ring = if checked { "border-primary" } else { "border-input" }
  let dot : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = if checked {
    [@UiNative.box(class="w-2 h-2 rounded-full bg-primary", [])]
  } else {
    []
  }
  @UiNative.box(
    class="inline-flex flex-row items-center gap-2.5 bg-transparent border-0 p-0 rounded-sm",
    on_press~,
    [
      @UiNative.box(
        class="w-4 h-4 rounded-full border \{ring} bg-field inline-flex flex-row items-center justify-center shrink-0",
        dot,
      ),
      gal_t(label, "text-sm text-foreground text-left"),
    ],
  )
}

///|
/// Web switch (`w-10 h-6 rounded-full p-0.5 bg-raised data-[sw=on]:bg-primary`).
fn gal_switch(
  checked : Bool,
  on_press : StudioMsg,
  aria_label~ : String,
  testid? : String,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let track = if checked { "bg-primary" } else { "bg-raised" }
  let thumb = if checked { " translate-x-4" } else { "" }
  aria_switch_box(
    class="relative inline-flex flex-row items-center w-10 h-6 rounded-full border-0 p-0.5 \{track} shrink-0",
    on_press~,
    aria_label~,
    checked~,
    testid?,
    [@UiNative.box(class="w-5 h-5 rounded-full bg-card shadow-sm\{thumb}", [])],
  )
}

///|
/// Web switch row panel (title + hint on the left, switch on the right).
fn gal_switch_row(
  title : String,
  hint : String,
  switch_node : @Ui.ViewNode[StudioMsg, @Ui.NoEnv],
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(
    class="flex flex-row items-center justify-between gap-3 p-3 rounded-(--radius-panel) bg-panel border border-border-soft",
    [
      @UiNative.box(class="flex flex-col min-w-0", [
        gal_t(title, "text-sm font-medium"),
        gal_t(hint, "text-xs text-muted-foreground"),
      ]),
      switch_node,
    ],
  )
}

///|
/// Web lines 651-678: overview / hero card.
fn[PProps] gal_hero(
  ctx : @Ui.ViewCtx[PProps],
  m : StudioModel,
  ds : @TailwindTokens.DesignSystemSpec,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let snap = m.snapshot
  let mode = if m.config.is_dark { "dark" } else { "light" }
  let target_label = match m.config.target.name().to_lower() {
    "soft" => "Soft"
    other => other.to_upper()
  }
  let dur = fn(k : String, fallback : Double) -> String {
    gal_num(ds.tokens.durations.get(k).unwrap_or(fallback).round())
  }
  let pinned = m.config.pinned_slots.length()
  let chips = [
    gal_chip(
      mode +
      " · " +
      target_label +
      (if m.config.enforce_wcag { "" } else { " raw" }),
    ),
    gal_chip(gal_num(m.config.shape.spacing_unit) + "px grid"),
    gal_chip(
      "\{m.config.shape.radius_style.name()} · \{m.config.shape.corner_curve.name()}",
    ),
    gal_chip("type ×" + gal_fixed(m.config.type_scale, 2)),
    gal_chip(
      "\{dur("fast", 150.0)} / \{dur("normal", 250.0)} / \{dur("slow", 400.0)}ms",
    ),
    gal_chip(
      if pinned > 0 {
        "\{pinned} slots pinned"
      } else {
        "solver-driven palette"
      },
    ),
  ]

  let slots : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for slot in snap.semantic_slots {
    let (name, hex, on_hex) = slot
    let shown = if m.config.pinned_slots.contains(name) {
      "◆ " + name
    } else {
      name
    }
    slots.push(
      @UiNative.box(
        class="flex flex-col justify-end h-16 p-2 rounded-(--radius-control) border border-border-soft text-left min-w-0 hover:-translate-y-0.5 bg-[\{hex}] text-[\{on_hex}]",
        tooltip="\{name} · \{hex.to_upper()}",
        [
          gal_t(
            shown,
            "text-[10px] font-semibold truncate leading-tight text-[\{on_hex}]",
          ),
          gal_t(
            hex.to_upper(),
            "text-[10px] font-mono truncate leading-tight text-[\{on_hex}]",
          ),
        ],
      ),
    )
  }

  let fills : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for f in snap.fills {
    let dark_ink = f.on_hex.to_upper() != "#FFFFFF"
    let tag = if f.adjusted {
      "fill adjusted"
    } else if dark_ink {
      "light fill · dark ink"
    } else if f.wcag21_picks_black {
      "white kept"
    } else {
      "unchanged"
    }
    let dot = "w-3.5 h-3.5 rounded-full border border-border-soft shrink-0 inline-block"
    fills.push(
      @UiNative.box(
        class="flex flex-col gap-2 p-2.5 rounded-(--radius-panel) bg-panel border border-border-soft min-w-0",
        [
          @UiNative.box(
            class="h-9 rounded-(--radius-control) inline-flex flex-row items-center justify-center shadow-(--shadow-control) bg-[\{f.fill_hex}] text-[\{f.on_hex}]",
            [
              gal_t(
                f.name,
                "text-sm font-semibold capitalize text-[\{f.on_hex}]",
              ),
            ],
          ),
          @UiNative.box(class="flex flex-row items-center gap-1 min-w-0", [
            @UiNative.box(class="\{dot} bg-[\{f.seed_hex}]", []),
            gal_t("→", "text-[10px] font-mono text-muted-foreground"),
            @UiNative.box(class="\{dot} bg-[\{f.fill_hex}]", []),
            gal_t(
              f.fill_hex.to_upper(),
              "text-[10px] font-mono text-muted-foreground truncate",
            ),
          ]),
          gal_t(
            "\{gal_fixed(f.wcag, 2)}:1 · Lc \{f.apca.abs().round().to_int()}",
            "text-[10px] font-mono text-muted-foreground leading-tight truncate",
          ),
          if f.adjusted {
            @UiNative.box(
              class="self-start max-w-full px-1.5 py-0.5 rounded-full bg-success-soft border border-success",
              [gal_t(tag, "text-[10px] font-semibold whitespace-nowrap")],
            )
          } else {
            @UiNative.box(
              class="self-start max-w-full px-1.5 py-0.5 rounded-full bg-card [backdrop-filter:var(--surface-backdrop)] border border-border",
              [
                gal_t(
                  tag, "text-[10px] font-semibold text-muted-foreground whitespace-nowrap",
                ),
              ],
            )
          },
        ],
      ),
    )
  }

  let body = "text-base text-muted-foreground"
  let code = "font-mono text-sm leading-6 text-foreground"
  @UiNative.box(
    class="relative overflow-hidden p-7 rounded-(--radius-card) bg-card [backdrop-filter:var(--surface-backdrop)] text-card-foreground border border-border shadow-(--shadow-card) grid grid-cols-1 xl:grid-cols-12 gap-8 min-w-0",
    [
      @UiNative.box(class="xl:col-span-5 flex flex-col gap-4 min-w-0", [
        gal_t("Design System Program", gal_eyebrow_cls),
        gal_p(
          hero_display_title(m.active_preset_id, m.config.name),
          "text-4xl font-semibold tracking-tight font-display text-balance [text-shadow:var(--display-shadow)] [text-transform:var(--label-case)]",
        ),
        gal_rich("max-w-prose", [
          ("One ", body),
          ("DesignSystemSpec ", code),
          (
            "drives everything below — colors, spacing, radii, corner curve, borders, type, elevation, durations, and springs — compiled live by ",
            body,
          ),
          ("TailwindSheet", code),
          (".", body),
        ]),
        @UiNative.box(class="flex flex-row flex-wrap gap-2", chips),
        @UiNative.box(class="flex flex-row flex-wrap gap-2 pt-1", [
          gal_btn(ctx, m.dispatch_ref, "Export to HOLT", on_press=JumpToExport),
          gal_btn(
            ctx,
            m.dispatch_ref,
            "Open Spring Lab",
            tone="secondary",
            on_press=OpenSpringLab,
            testid="gallery-open-spring-lab",
          ),
        ]),
      ]),
      @UiNative.box(class="xl:col-span-7 flex flex-col gap-5 min-w-0", [
        @UiNative.box(class="flex flex-col gap-2", [
          @UiNative.box(
            class="flex flex-row items-center justify-between gap-2",
            [
              gal_t("HOLT SemanticPalette", gal_caption_cls),
              gal_t(mode, "text-xs font-mono text-muted-foreground"),
            ],
          ),
          @UiNative.box(
            class=if m.viewport_w < 900.0 {
              "grid grid-cols-3 gap-2"
            } else {
              "grid grid-cols-4 sm:grid-cols-6 gap-2"
            },
            slots,
          ),
        ]),
        @UiNative.box(class="flex flex-col gap-2", [
          @UiNative.box(
            class="flex flex-row items-center justify-between gap-2",
            [
              gal_t("Solid fill solver · APCA + OKLCH", gal_caption_cls),
              gal_t("seed → fill + on-color", "text-xs text-muted-foreground"),
            ],
          ),
          @UiNative.box(
            class=if m.viewport_w < 900.0 {
              "grid grid-cols-2 gap-2"
            } else {
              "grid grid-cols-1 sm:grid-cols-5 gap-2"
            },
            fills,
          ),
        ]),
      ]),
    ],
  )
}

///|
/// Web lines 682-734: Buttons & Badges.
fn[PProps] gal_buttons(
  ctx : @Ui.ViewCtx[PProps],
  dispatch_ref : Ref[(StudioMsg) -> Unit],
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let d = "text-sm text-muted-foreground"
  @UiNative.box(class=gal_section_cls, [
    gal_head(
      "Actions",
      "Buttons & Badges",
      [
        (
          "Solid fills carry a perceptually chosen on-color; press any button to feel the ",
          d,
        ),
        ("snappy ", "font-mono text-xs leading-5 text-muted-foreground"),
        ("spring.", d),
      ],
      [],
    ),
    @UiNative.box(class="flex flex-col gap-4", [
      @UiNative.box(class="flex flex-row flex-wrap items-center gap-2.5", [
        gal_btn(
          ctx,
          dispatch_ref,
          "Primary",
          on_press=GalleryShowToast("Primary", "Primary action triggered"),
          testid="gallery-primary-btn",
        ),
        gal_btn(
          ctx,
          dispatch_ref,
          "Secondary",
          tone="secondary",
          on_press=GalleryShowToast("Secondary", "Secondary action triggered"),
        ),
        gal_btn(
          ctx,
          dispatch_ref,
          "Outline",
          tone="outline",
          on_press=GalleryShowToast("Outline", "Outline action triggered"),
        ),
        gal_btn(
          ctx,
          dispatch_ref,
          "Ghost",
          tone="ghost",
          on_press=GalleryShowToast("Ghost", "Ghost action triggered"),
        ),
        gal_btn(
          ctx,
          dispatch_ref,
          "Delete",
          tone="destructive",
          on_press=GalleryShowToast("Delete", "Destructive action triggered"),
        ),
      ]),
      @UiNative.box(class="flex flex-row flex-wrap items-center gap-2.5", [
        gal_btn(
          ctx,
          dispatch_ref,
          "✓ Approve",
          tone="success",
          on_press=GalleryShowToast(
            "Approve", "Approved with APCA contrast check",
          ),
        ),
        gal_btn(
          ctx,
          dispatch_ref,
          "Review",
          tone="warning",
          on_press=GalleryShowToast("Review", "Queued for accessibility review"),
        ),
        gal_btn(
          ctx,
          dispatch_ref,
          "Details",
          tone="info",
          on_press=GalleryShowToast("Details", "Inspecting token details"),
        ),
        gal_btn(ctx, dispatch_ref, "Disabled", tone="outline", disabled=true),
        gal_btn(
          ctx,
          dispatch_ref,
          "Deploy",
          on_press=GalleryShowToast(
            "Deploy", "Deploying active DesignSystemSpec",
          ),
        ),
      ]),
      @UiNative.box(class="flex flex-row flex-wrap items-center gap-2.5", [
        gal_btn(
          ctx,
          dispatch_ref,
          "Small",
          size="sm",
          on_press=GalleryShowToast("Small", "Small button pressed"),
        ),
        gal_btn(
          ctx,
          dispatch_ref,
          "Medium",
          on_press=GalleryShowToast("Medium", "Medium button pressed"),
        ),
        gal_btn(
          ctx,
          dispatch_ref,
          "Large",
          size="lg",
          on_press=GalleryShowToast("Large", "Large button pressed"),
        ),
        gal_btn(
          ctx,
          dispatch_ref,
          "＋",
          tone="secondary",
          size="icon",
          on_press=GalleryShowToast("Add", "Icon add button pressed"),
        ),
        gal_btn(
          ctx,
          dispatch_ref,
          "⋯",
          tone="ghost",
          size="icon",
          on_press=GalleryShowToast("More", "Icon menu button pressed"),
        ),
      ]),
    ]),
    @UiNative.box(class="h-px bg-border-soft", []),
    @UiNative.box(class="flex flex-col gap-3", [
      gal_t("Badges & status", gal_caption_cls),
      @UiNative.box(class="flex flex-row flex-wrap items-center gap-2", [
        gal_badge(ctx, "Primary", "primary"),
        gal_badge(ctx, "Success", "success"),
        gal_badge(ctx, "Warning", "warning"),
        gal_badge(ctx, "Danger", "destructive"),
        gal_badge(ctx, "Info", "info"),
        gal_badge(ctx, "Neutral", "neutral"),
      ]),
      @UiNative.box(class="flex flex-row flex-wrap items-center gap-2", [
        gal_status(ctx, "Healthy", "success"),
        gal_status(ctx, "Degraded", "warning"),
        gal_status(ctx, "Down", "destructive"),
        gal_status(ctx, "Syncing", "info"),
        @UiNative.kbd(ctx, text="⌘K", class="px-1.5"),
      ]),
    ]),
  ])
}

///|
/// Web lines 737-805: Form Controls (decomposed into memoized sub-blocks so toggling
/// a switch or checkbox only rebuilds its ~12-node slice).
fn gal_forms_head() -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let d = "text-sm text-muted-foreground"
  gal_head(
    "Inputs",
    "Form Controls",
    [
      ("Fields, selection controls, and a switch whose thumb rides the ", d),
      ("bouncy ", "font-mono text-xs leading-5 text-muted-foreground"),
      ("spring. Everything here is live.", d),
    ],
    [],
  )
}

///|
fn gal_with_aria_label(
  node : @Ui.ViewNode[StudioMsg, @Ui.NoEnv],
  label : String,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  match node.to_vnode() {
    @Ui.VNode::Element(
      tag~,
      key~,
      ref_name~,
      attrs~,
      dyn_attrs~,
      props~,
      events~,
      children~,
    ) => {
      let mut b : @Ui.ViewBuilder[StudioMsg, @Ui.NoEnv] = @Ui.ViewBuilder::make(
        tag,
      )
      match key {
        Some(k) => b = b.key(k)
        None => ()
      }
      match ref_name {
        Some(r) => {
          let er : @Ui.ElemRef[Unit] = @Ui.elem_ref(r)
          b = b.ref_(er)
        }
        None => ()
      }
      for pair in attrs {
        b = b.attr(pair.0, pair.1)
      }
      b = b.attr("aria-label", label)
      for pair in dyn_attrs {
        b = b.dyn_attr(pair.0, pair.1)
      }
      for pair in props {
        match pair.1 {
          Str(s) => b = b.prop_str(pair.0, s)
          Bool(flag) => b = b.prop_bool(pair.0, flag)
          Num(n) => b = b.prop_num(pair.0, n)
          Bytes(bytes) => b = b.prop_bytes(pair.0, bytes)
        }
      }
      for ev in events {
        b = b.on_ex(ev.event, ev.handler, prevent_default=ev.prevent_default)
      }
      let wrapped : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = Array(
        capacity=children.length(),
      )
      for c in children {
        wrapped.push(@Ui.ViewNode::from_vnode(c))
      }
      b.children(wrapped)
    }
    _ => node
  }
}

///|
fn gal_forms_inputs(
  gallery_input : String,
  gallery_email : String,
  gallery_region : String,
  gallery_region_open : Bool,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let field_label = "text-sm font-medium text-foreground"
  let regions = [
    ("us-east", "us-east · Virginia"),
    ("eu-west", "eu-west · Dublin"),
    ("ap-northeast", "ap-northeast · Tokyo"),
  ]
  let mut region_label = gallery_region
  for r in regions {
    if r.0 == gallery_region {
      region_label = r.1
    }
  }
  let region_children : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
    @UiNative.box(
      key="gal-region-btn",
      class=gal_field_cls + " flex flex-row items-center justify-between gap-2",
      on_press=GalleryToggleRegion,
      testid="gallery-region-select",
      [
        gal_t(region_label, "text-sm text-foreground truncate"),
        gal_t("⌄", "text-sm text-foreground shrink-0"),
      ],
    ),
  ]
  if gallery_region_open {
    let opts : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
    for r in regions {
      opts.push(
        @UiNative.box(
          key="gal-region-\{r.0}",
          class="w-full flex flex-row items-center justify-between gap-6 h-8 px-2.5 rounded-(--radius-control) bg-transparent border-0 hover:bg-hover",
          on_press=GallerySetRegion(r.0),
          testid="gallery-region-option-\{r.0}",
          [gal_t(r.1, "text-sm text-left text-foreground")],
        ),
      )
    }
    region_children.push(
      @UiNative.box(
        key="gal-region-menu",
        class="absolute z-20 top-full left-0 right-0 mt-2 p-1.5 rounded-(--radius-panel) bg-popover [backdrop-filter:var(--surface-backdrop)] text-popover-foreground border border-border shadow-lg flex flex-col",
        testid="gal-region-menu",
        opts,
      ),
    )
  }
  @UiNative.box(
    key="gal-forms-inputs",
    class="grid grid-cols-1 sm:grid-cols-2 gap-4",
    testid="gal-forms-inputs",
    [
      @UiNative.box(class="flex flex-col gap-1.5 min-w-0", [
        gal_t("Workspace name", field_label),
        gal_with_aria_label(
          @UiNative.text_field(
            value=gallery_input,
            on_edit=fn(s) { GallerySetInput(s) },
            class=gal_field_cls,
            testid="gallery-input",
          ),
          "Workspace name",
        ),
      ]),
      @UiNative.box(
        class="flex flex-col gap-1.5 min-w-0",
        testid="gal-region-cell",
        [
          gal_t("Region", field_label),
          @UiNative.box(class="relative", region_children),
        ],
      ),
      @UiNative.box(class="flex flex-col gap-1.5 min-w-0", [
        gal_t("Email", field_label),
        gal_with_aria_label(
          @UiNative.text_field(
            value=gallery_email,
            on_edit=fn(s) { GallerySetEmail(s) },
            class=gal_field_cls,
            testid="gallery-email-input",
          ),
          "Email",
        ),
        @UiNative.box(
          class="self-start max-w-full min-w-0 px-2 py-0.5 rounded bg-destructive-soft border border-destructive",
          [
            gal_p(
              "Enter a complete address, e.g. design@opraying.dev", "text-xs text-foreground font-medium",
            ),
          ],
        ),
      ]),
      @UiNative.box(
        class="flex flex-col gap-1.5 min-w-0",
        testid="gal-apikey-cell",
        [
          gal_t("API key", field_label),
          gal_with_aria_label(
            @UiNative.text_field(
              value="sk-live-••••••••",
              on_edit=fn(s) { GallerySetInput(s) },
              disabled=true,
              class=gal_field_cls + " opacity-50",
              testid="gallery-apikey-input",
            ),
            "API key",
          ),
          gal_p(
            "Managed by your organization.", "text-xs text-muted-foreground font-normal",
          ),
        ],
      ),
    ],
  )
}

///|
fn gal_forms_checks(
  wcag : Bool,
  dark : Bool,
  corners : Bool,
  radio : String,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(
    key="gal-forms-checks",
    class="grid grid-cols-1 sm:grid-cols-2 gap-5",
    [
      @UiNative.box(class="flex flex-col gap-3", [
        gal_t("Checkboxes", gal_caption_cls),
        gal_checkbox(
          "Enforce WCAG contrast",
          wcag,
          GalleryToggleWcag,
          testid="gallery-checkbox",
        ),
        gal_checkbox("Ship dark appearance", dark, GalleryToggleDark),
        gal_checkbox("Use continuous corners", corners, GalleryToggleCorners),
      ]),
      @UiNative.box(class="flex flex-col gap-3", [
        gal_t("Radio group", gal_caption_cls),
        gal_radio("Compact", radio == "compact", GallerySetRadio("compact")),
        gal_radio(
          "Comfortable",
          radio == "comfortable",
          GallerySetRadio("comfortable"),
        ),
        gal_radio("Spacious", radio == "spacious", GallerySetRadio("spacious")),
      ]),
    ],
  )
}

///|
fn gal_forms_switches(
  motion : Bool,
  autosave : Bool,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(key="gal-forms-switches", class="flex flex-col gap-3", [
    gal_switch_row(
      "Reduce motion",
      "Swap springs for short fades.",
      gal_switch(motion, GalleryToggleMotion, aria_label="Reduce motion"),
    ),
    gal_switch_row(
      "Autosave drafts",
      "Keeps your work in this browser.",
      gal_switch(
        autosave,
        GalleryToggleAutosave,
        aria_label="Autosave drafts",
        testid="gallery-switch",
      ),
    ),
  ])
}

///|
fn[PProps] gal_forms_slider(
  ctx : @Ui.ViewCtx[PProps],
  dispatch_ref : Ref[(StudioMsg) -> Unit],
  slider : Double,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let field_label = "text-sm font-medium text-foreground"
  let step_btn = "w-9 h-9 bg-transparent border-0 hover:bg-hover flex flex-row items-center justify-center"
  @UiNative.box(
    key="gal-forms-slider",
    class="grid grid-cols-1 sm:grid-cols-2 gap-5 items-end",
    [
      @UiNative.box(class="flex flex-col gap-2", [
        @UiNative.box(class="flex flex-row items-center justify-between", [
          gal_t("Sampling temperature", field_label),
          gal_t(
            gal_fixed(slider / 100.0, 2),
            "font-mono text-xs text-muted-foreground",
          ),
        ]),
        @UiKitComponents.slider(
          ctx,
          value=@Ui.Bind::of(slider, fn(v) {
            (dispatch_ref.val)(GallerySetSlider(v))
          }),
          min=0.0,
          max=100.0,
          label="Sampling temperature",
          testid="gallery-slider",
        ),
      ]),
      @UiNative.box(class="flex flex-col gap-2", [
        gal_t("Replicas", "text-sm font-medium"),
        @UiNative.box(
          class="inline-flex flex-row items-center self-start rounded-(--radius-control) border border-input bg-field overflow-hidden",
          [
            @UiNative.box(class=step_btn, [
              gal_t("−", "text-base text-foreground"),
            ]),
            gal_t(
              "3", "w-12 text-center text-sm font-mono font-semibold tabular-nums",
            ),
            @UiNative.box(class=step_btn, [
              gal_t("＋", "text-base text-foreground"),
            ]),
          ],
        ),
      ]),
    ],
  )
}

///|
fn gal_forms(
  ctx : @Ui.ViewCtx[GalFormsProps],
  m : StudioModel,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(key="gal-forms", class=gal_section_cls, [
    ctx.child_on(
      gal_forms_head_comp,
      (),
      on_emit=forward_msg,
      key="gal-forms-head",
    ),
    ctx.child_on(
      gal_forms_inputs_comp,
      {
        gallery_input: m.gallery_input,
        gallery_email: m.gallery_email,
        gallery_region: m.gallery_region,
        gallery_region_open: m.gallery_region_open,
      },
      on_emit=forward_msg,
      key="gal-forms-inputs",
    ),
    ctx.child_on(
      gal_forms_checks_comp,
      {
        wcag: m.gallery_checked_wcag,
        dark: m.gallery_checked_dark,
        corners: m.gallery_checked_corners,
        radio: m.gallery_radio,
      },
      on_emit=forward_msg,
      key="gal-forms-checks",
    ),
    ctx.child_on(
      gal_forms_switches_comp,
      { motion: m.gallery_switch_motion, autosave: m.gallery_switch_autosave, },
      on_emit=forward_msg,
      key="gal-forms-switches",
    ),
    ctx.child_on(
      gal_forms_slider_comp,
      {
        snapshot: m.snapshot,
        slider: m.gallery_slider,
        dispatch_ref: m.dispatch_ref,
      },
      on_emit=forward_msg,
      key="gal-forms-slider",
    ),
  ])
}

///|
/// Web lines 809-842: Typography Scale.
fn gal_typography(
  m : StudioModel,
  ds : @TailwindTokens.DesignSystemSpec,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let d = "text-sm text-muted-foreground"
  let c = "font-mono text-xs leading-5 text-muted-foreground"
  let ramp = [
    ("6xl", "text-6xl font-semibold tracking-tighter", 60.0, 60.0),
    ("5xl", "text-5xl font-semibold tracking-tighter", 48.0, 48.0),
    ("4xl", "text-4xl font-semibold tracking-tight", 36.0, 40.0),
    ("3xl", "text-3xl font-semibold tracking-tight", 30.0, 36.0),
    ("2xl", "text-2xl font-semibold tracking-tight", 24.0, 32.0),
    ("xl", "text-xl font-medium", 20.0, 28.0),
    ("lg", "text-lg font-medium", 18.0, 28.0),
    ("base", "text-base font-normal", 16.0, 24.0),
    ("sm", "text-sm font-normal", 14.0, 20.0),
    ("xs", "text-xs font-normal", 12.0, 16.0),
  ]
  let rows : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for r in ramp {
    let (name, cls, base_size, base_lh) = r
    let (size, lh) = match ds.tokens.text_scale.get(name) {
      Some(e) => (e.font_size, e.line_height)
      None =>
        (
          base_size * m.config.type_scale,
          base_lh * m.config.type_scale * m.config.type_leading,
        )
    }
    // Web parent: `divide-y divide-border-soft` (`> :not(:first-child)` gets
    // a top hairline). Child selectors are not resolved natively, so each row
    // after the first carries the equivalent border itself.
    let divide = if rows.is_empty() {
      ""
    } else {
      " border-t border-border-soft"
    }
    rows.push(
      @UiNative.box(
        class="grid grid-cols-[76px_1fr] sm:grid-cols-[76px_1fr_auto] items-baseline gap-4 py-3 min-w-0" +
          divide,
        [
          gal_t(
            "text-" + name,
            "text-xs font-mono font-semibold text-text-accent whitespace-nowrap",
          ),
          gal_t(
            "The quick brown fox jumps",
            "\{cls} font-display truncate min-w-0",
          ),
          gal_t(
            "\{gal_num(size)}px / \{gal_num(lh)}px",
            "text-xs font-mono text-muted-foreground whitespace-nowrap",
          ),
        ],
      ),
    )
  }
  let font_name = "text-xs font-mono text-muted-foreground truncate"
  let panel = "p-5 rounded-(--radius-panel) bg-panel border border-border-soft flex flex-col gap-3"
  @UiNative.box(class=gal_section_cls, [
    gal_head(
      "Type",
      "Typography Scale",
      [
        ("The ", d),
        ("text_scale ", c),
        ("ramp as compiled into ", d),
        ("text-* ", c),
        (
          "utilities. Scale and leading multiply every step; fonts come from ", d,
        ),
        ("fonts.sans / display / mono", c),
        (".", d),
      ],
      [
        gal_chip(
          "×\{gal_fixed(m.config.type_scale, 2)} · leading ×\{gal_fixed(m.config.type_leading, 2)}",
        ),
      ],
    ),
    @UiNative.box(class="grid grid-cols-1 xl:grid-cols-12 gap-8", [
      @UiNative.box(
        class="xl:col-span-8 flex flex-col divide-y divide-border-soft min-w-0",
        rows,
      ),
      @UiNative.box(class="xl:col-span-4 flex flex-col gap-4 min-w-0", [
        @UiNative.box(class=panel, [
          gal_t("Display · font-display", gal_caption_cls),
          gal_t(
            "Aa Gg", "text-5xl font-semibold tracking-tighter font-display leading-none",
          ),
          gal_t(m.config.shape.font_sans, font_name),
        ]),
        @UiNative.box(class=panel, [
          gal_t("Body · font-sans", gal_caption_cls),
          gal_p(
            "Design systems are promises about consistency. Type carries most of them.",
            "text-base font-sans",
          ),
          gal_p(
            "Secondary copy sits one step down and one tone lighter, never below 4.5:1.",
            "text-sm text-muted-foreground font-sans",
          ),
          gal_t(m.config.shape.font_sans, font_name),
        ]),
        @UiNative.box(
          class="p-5 rounded-(--radius-panel) bg-code text-code-foreground border border-border-soft flex flex-col gap-2",
          [
            gal_t("Code · font-mono", gal_caption_cls),
            gal_p(
              "let spec = studio_theme()\nspec.resolve_color(\"accent\")\n0123456789 → ≠ ≤ ≥",
              "text-sm font-mono leading-relaxed whitespace-pre text-code-foreground",
            ),
            gal_t(m.config.shape.font_mono, font_name),
          ],
        ),
      ]),
    ]),
  ])
}

///|
/// Web lines 846-876: Elevation & Shadow.
fn gal_elevation(
  m : StudioModel,
  ds : @TailwindTokens.DesignSystemSpec,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let d = "text-sm text-muted-foreground"
  let tile = fn(
    name : String,
    note : String,
    cls : String,
  ) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
    @UiNative.box(
      class="h-20 min-w-0 px-1 overflow-hidden rounded-(--radius-card) bg-card [backdrop-filter:var(--surface-backdrop)] \{cls} flex flex-col items-center justify-center gap-0.5",
      [
        gal_t(
          name, "text-sm font-semibold whitespace-nowrap max-w-full truncate",
        ),
        gal_t(note, "text-xs text-muted-foreground max-w-full truncate"),
      ],
    )
  }
  let readout : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for k in ["control", "card", "lg"] {
    let css = match ds.resolve_shadow(k) {
      Some(layers) => @TailwindTokens.box_shadows_to_css(layers)
      None => "none"
    }
    readout.push(
      gal_t(
        "--shadow-\{k}: \{css}",
        "text-xs font-mono text-muted-foreground truncate",
      ),
    )
  }
  let rung = fn(
    name : String,
    cls : String,
  ) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
    @UiNative.box(
      class="h-16 min-w-0 overflow-hidden \{cls} flex flex-row items-end p-2",
      [gal_t(name, "text-xs font-mono max-w-full truncate")],
    )
  }
  @UiNative.box(class=gal_section_cls, [
    gal_head(
      "Depth",
      "Elevation & Shadow",
      [
        ("The shadow ladder after ", d),
        (
          "shadow_strength ", "font-mono text-xs leading-5 text-muted-foreground",
        ),
        ("scaling. Hover a tile to lift it one level.", d),
      ],
      [gal_chip("strength ×" + gal_fixed(m.config.shape.shadow_strength, 1))],
    ),
    @UiNative.box(
      class=if m.viewport_w < 900.0 {
        "p-4 rounded-(--radius-panel) bg-panel border border-border-soft grid grid-cols-2 gap-4"
      } else {
        "p-6 rounded-(--radius-panel) bg-panel border border-border-soft grid grid-cols-2 sm:grid-cols-4 gap-5"
      },
      [
        tile(
          "2xs", "hairline", "shadow-2xs hover:shadow-xs hover:-translate-y-0.5",
        ),
        tile(
          "xs", "control", "shadow-xs hover:shadow-sm hover:-translate-y-0.5",
        ),
        tile("sm", "card", "shadow-sm hover:shadow-md hover:-translate-y-0.5"),
        tile(
          "md", "dropdown", "shadow-md hover:shadow-lg hover:-translate-y-0.5",
        ),
        tile("lg", "popover", "shadow-lg hover:shadow-xl hover:-translate-y-1"),
        tile("xl", "dialog", "shadow-xl hover:shadow-2xl hover:-translate-y-1"),
        tile("2xl", "sheet", "shadow-2xl hover:-translate-y-1"),
        tile(
          "--shadow-card", "token", "border border-border shadow-(--shadow-card)",
        ),
      ],
    ),
    @UiNative.box(class="flex flex-col gap-1", readout),
    @UiNative.box(class="flex flex-col gap-3", [
      gal_t("Surface ladder (HOLT)", gal_caption_cls),
      @UiNative.box(
        class=if m.viewport_w < 900.0 {
          "grid grid-cols-2 gap-0 rounded-(--radius-panel) border border-border overflow-hidden"
        } else {
          "grid grid-cols-4 gap-0 rounded-(--radius-panel) border border-border overflow-hidden"
        },
        [
          rung("canvas", "bg-canvas"),
          rung("surface", "bg-surface border-l border-border-soft"),
          rung("panel", "bg-panel border-l border-border-soft"),
          rung("raised", "bg-raised border-l border-border-soft"),
        ],
      ),
    ]),
  ])
}

///|
/// Web lines 879-923: Radius, Borders & Spacing.
fn gal_shape(
  m : StudioModel,
  ds : @TailwindTokens.DesignSystemSpec,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let d = "text-sm text-muted-foreground"
  let mono = "text-xs font-mono"
  let mono_muted = "text-xs font-mono text-muted-foreground"
  let radii : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for k in ["xs", "sm", "md", "lg", "xl", "2xl", "3xl", "full"] {
    radii.push(
      @UiNative.box(class="flex flex-col items-center gap-1.5 min-w-0", [
        @UiNative.box(
          class="w-full aspect-square bg-accent border border-primary rounded-\{k}",
          [],
        ),
        gal_t(k, mono + " max-w-full truncate"),
        gal_t(
          if k == "full" {
            "∞"
          } else {
            gal_radius_text(ds, k)
          },
          mono_muted + " max-w-full truncate",
        ),
      ]),
    )
  }
  let borders : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for
    b in [
      ("default", "border-w"),
      ("card", "border-w-card"),
      ("control", "border-w-control"),
    ] {
    let w = ds.resolve_number(b.1).unwrap_or(m.config.shape.border_width)
    borders.push(
      @UiNative.box(class="flex flex-row items-center gap-3", [
        gal_t(b.0, "w-16 text-xs font-mono text-muted-foreground shrink-0"),
        @UiNative.box(
          class="flex-1 h-8 rounded-(--radius-control) bg-panel border-solid border-primary border-[\{gal_num(w)}px]",
          [],
        ),
        gal_t(gal_num(w) + "px", mono_muted),
      ]),
    )
  }
  let spacing : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for n in [1, 2, 4, 6, 8, 12, 16, 24] {
    spacing.push(
      @UiNative.box(class="flex flex-row items-center gap-2", [
        gal_t(n.to_string(), "w-8 text-xs font-mono text-muted-foreground"),
        @UiNative.box(class="h-2.5 w-\{n} bg-primary rounded-xs", []),
        gal_t(
          gal_num(n.to_double() * m.config.shape.spacing_unit) + "px",
          mono_muted,
        ),
      ]),
    )
  }
  @UiNative.box(class=gal_section_cls, [
    gal_head(
      "Shape",
      "Radius, Borders & Spacing",
      [
        (
          "Radii follow the style and scale (or your overrides); the corner curve is applied with CSS ",
          d,
        ),
        ("corner-shape ", "font-mono text-xs leading-5 text-muted-foreground"),
        ("where supported.", d),
      ],
      [
        gal_chip(
          "\{m.config.shape.radius_style.name()} ×\{gal_num(m.config.shape.radius_scale)} · \{m.config.shape.corner_curve.name()}",
        ),
      ],
    ),
    @UiNative.box(
      class=if m.viewport_w < 900.0 {
        "grid grid-cols-4 gap-3"
      } else {
        "grid grid-cols-4 sm:grid-cols-8 gap-3"
      },
      radii,
    ),
    @UiNative.box(
      class=if m.viewport_w < 900.0 {
        "grid grid-cols-1 gap-3"
      } else {
        "grid grid-cols-3 gap-3"
      },
      [
        @UiNative.box(
          class="h-16 bg-primary text-primary-foreground rounded-(--radius-control) flex flex-col items-center justify-center",
          [
            gal_t("control", "text-sm font-semibold text-primary-foreground"),
            gal_t(
              gal_radius_text(ds, "control"),
              "text-xs font-mono opacity-90 text-primary-foreground",
            ),
          ],
        ),
        @UiNative.box(
          class="h-16 bg-panel border border-border rounded-(--radius-panel) flex flex-col items-center justify-center",
          [
            gal_t("panel", "text-sm font-semibold"),
            gal_t(gal_radius_text(ds, "panel"), mono_muted),
          ],
        ),
        @UiNative.box(
          class="h-16 bg-card [backdrop-filter:var(--surface-backdrop)] border border-border shadow-(--shadow-card) rounded-(--radius-card) flex flex-col items-center justify-center",
          [
            gal_t("card", "text-sm font-semibold"),
            gal_t(gal_radius_text(ds, "card"), mono_muted),
          ],
        ),
      ],
    ),
    @UiNative.box(class="grid grid-cols-1 sm:grid-cols-2 gap-5", [
      @UiNative.box(class="flex flex-col gap-3", [
        gal_t("Border widths", gal_caption_cls),
        @UiNative.box(class="flex flex-col gap-2", borders),
      ]),
      @UiNative.box(class="flex flex-col gap-3", [
        gal_t("Spacing scale", gal_caption_cls),
        @UiNative.box(class="flex flex-col gap-1.5", spacing),
      ]),
    ]),
  ])
}

///|
/// Web lines 927-1010: Motion & Spring Lab (static: the "bouncy" spring is selected,
/// tracks and stage rest in their initial state).
fn[PProps] gal_motion(
  ctx : @Ui.ViewCtx[PProps],
  dispatch_ref : Ref[(StudioMsg) -> Unit],
  ds : @TailwindTokens.DesignSystemSpec,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let d = "text-sm text-muted-foreground"
  let c = "font-mono text-xs leading-5 text-muted-foreground"
  let dur = fn(k : String, fallback : Double) -> String {
    gal_num(ds.tokens.durations.get(k).unwrap_or(fallback).round())
  }
  let spring_names = ["snappy", "bouncy", "gentle", "smooth", "interactive"]
  let active = "bouncy"
  let (stiffness, damping, mass) = ds.tokens.springs
    .get(active)
    .unwrap_or((223.8, 16.5, 1.0))
  let ratio = damping / (2.0 * (stiffness * mass).sqrt())
  let settle_ms = @UiNative.spring_settle_ms(stiffness~, damping~, mass~)
    .round()
    .to_int()

  let track = fn(
    name : String,
    value : String,
  ) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
    @UiNative.box(class="flex flex-col gap-1.5", [
      @UiNative.box(class="flex flex-row items-center justify-between", [
        gal_t(name, "text-xs font-mono font-semibold"),
        gal_t(value, "text-xs font-mono text-muted-foreground"),
      ]),
      @UiNative.box(
        class="relative h-8 rounded-full bg-panel border border-border-soft overflow-hidden",
        [
          @UiNative.box(
            class="absolute inset-y-0 left-0 w-8 rounded-full bg-accent",
            [],
          ),
          @UiNative.box(
            class="absolute top-1 left-1 w-6 h-6 rounded-full bg-primary shadow-sm",
            [],
          ),
        ],
      ),
    ])
  }
  let usage = fn(
    what : String,
    token : String,
  ) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
    @UiNative.box(class="flex flex-row items-center justify-between gap-3", [
      gal_p(what, "text-sm"),
      gal_p(token, "font-mono text-xs text-muted-foreground"),
    ])
  }

  let chips : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for n in spring_names {
    let on = n == active
    chips.push(
      @UiNative.box(
        class=if on {
          "h-8 px-3 rounded-(--radius-control) border border-primary bg-primary text-primary-foreground flex flex-row items-center justify-center"
        } else {
          "h-8 px-3 rounded-(--radius-control) border border-border bg-card text-foreground hover:bg-hover flex flex-row items-center justify-center"
        },
        [
          gal_t(
            n,
            if on {
              "text-xs font-semibold text-primary-foreground [text-transform:var(--label-case)] [letter-spacing:var(--label-tracking)]"
            } else {
              "text-xs font-semibold text-foreground [text-transform:var(--label-case)] [letter-spacing:var(--label-tracking)]"
            },
          ),
        ],
      ),
    )
  }
  let stat = fn(text : String) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
    @UiNative.box(
      class="inline-flex flex-row items-center h-6 px-2 rounded-full bg-panel border border-border-soft whitespace-nowrap",
      [gal_t(text, "text-xs font-mono text-muted-foreground")],
    )
  }

  // Step response curve rendered on a single `UiCanvas` (`HDB1`) view (`gallery-spring-canvas`)
  // plus the 3 crisp captions.
  let vw = 480.0
  let vh = 220.0
  let pad = 18.0
  let easing = @UiNative.Easing::Spring(stiffness~, damping~, mass~)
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
  }
  hi = hi + 0.05
  lo = lo - 0.03
  let sy = fn(v : Double) -> Double {
    vh - pad - (vh - 2.0 * pad) * (v - lo) / (hi - lo)
  }
  let pct = fn(v : Double, of : Double) -> String {
    gal_fixed(v * 100.0 / of, 2)
  }
  let side = pct(pad, vw)
  let curve : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
    @UiNative.with_class(
      @UiNative.canvas_view(
        key=GALLERY_SPRING_CANVAS_TESTID,
        testid=GALLERY_SPRING_CANVAS_TESTID,
      ),
      "absolute inset-0 w-full h-full",
    ),
    @UiNative.box(
      key="spring-lbl-target",
      class="absolute right-[\{side}%] top-[\{pct(sy(1.0) - 14.0, vh)}%]",
      [gal_t("target", "text-[6px] leading-none text-foreground opacity-60")],
    ),
    @UiNative.box(
      key="spring-lbl-0ms",
      class="absolute left-[\{side}%] bottom-[1%]",
      [gal_t("0ms", "text-[6px] leading-none text-foreground opacity-60")],
    ),
    @UiNative.box(
      key="spring-lbl-settle",
      class="absolute right-[\{side}%] bottom-[1%]",
      [
        gal_t(
          "\{settle_ms}ms",
          "text-[6px] leading-none text-foreground opacity-60",
        ),
      ],
    ),
  ]

  let panel = "p-4 rounded-(--radius-panel) bg-panel border border-border-soft flex flex-col"
  @UiNative.box(
    class=gal_section_cls,
    testid="gallery-spring-lab",
    ref_=spring_lab_ref,
    [
      gal_head(
        "Motion",
        "Motion & Spring Lab",
        [
          (
            "Durations and springs are tokens too. Springs are simulated in closed form by MoonBit and compiled into ",
            d,
          ),
          ("ease-spring-* ", c),
          ("utilities as CSS ", d),
          ("linear() ", c),
          (
            "easings — tune stiffness, damping, and mass in the Motion panel and everything on this page follows.",
            d,
          ),
        ],
        [
          gal_chip(
            "\{spring_names.length()} springs · \{dur("fast", 150.0)}/\{dur("normal", 250.0)}/\{dur("slow", 400.0)}ms",
          ),
        ],
      ),
      @UiNative.box(class="grid grid-cols-1 xl:grid-cols-12 gap-6", [
        @UiNative.box(class="xl:col-span-4 flex flex-col gap-4 min-w-0", [
          @UiNative.box(
            class="flex flex-row items-center justify-between gap-2",
            [
              gal_t("Durations", gal_caption_cls),
              gal_btn(
                ctx,
                dispatch_ref,
                "▶ Play",
                tone="secondary",
                size="sm",
                on_press=GalleryShowToast(
                  "Durations", "Previewing fast / normal / slow motion tracks",
                ),
              ),
            ],
          ),
          @UiNative.box(class="flex flex-col gap-4", [
            track("duration-fast", dur("fast", 150.0) + "ms"),
            track("duration-normal", dur("normal", 250.0) + "ms"),
            track("duration-slow", dur("slow", 400.0) + "ms"),
          ]),
          @UiNative.box(class=panel + " gap-3", [
            gal_t("Where they are used", gal_caption_cls),
            @UiNative.box(class="flex flex-col gap-2", [
              usage("Hover & focus tints", "duration-fast"),
              usage("Switch track, scrim fades", "duration-normal"),
              usage("Accordion, progress", "duration-slow"),
              usage("Press feedback, tabs, popovers", "spring snappy"),
              usage("Switch thumb, dialog, toast", "spring bouncy"),
            ]),
          ]),
        ]),
        @UiNative.box(class="xl:col-span-8 flex flex-col gap-4 min-w-0", [
          @UiNative.box(
            class="flex flex-row flex-wrap items-center justify-between gap-3",
            [
              @UiNative.box(class="flex flex-row flex-wrap gap-1.5", chips),
              @UiNative.box(
                class="flex flex-row flex-wrap items-center gap-2",
                [
                  stat("stiffness " + gal_num(stiffness)),
                  stat("damping " + gal_num(damping)),
                  stat("mass " + gal_num(mass)),
                  stat("ζ " + gal_fixed(ratio, 2)),
                ],
              ),
            ],
          ),
          @UiNative.box(class="grid grid-cols-1 lg:grid-cols-2 gap-4", [
            @UiNative.box(class=panel + " gap-2 min-w-0", [
              @UiNative.box(
                class="flex flex-row items-center justify-between gap-2",
                [
                  gal_t("Step response", gal_caption_cls),
                  gal_t(
                    "settles in \{settle_ms}ms",
                    "text-xs font-mono text-muted-foreground",
                  ),
                ],
              ),
              @UiNative.box(
                class="relative w-full aspect-[480/220] text-foreground",
                curve,
              ),
            ]),
            @UiNative.box(class=panel + " gap-3 min-w-0", [
              @UiNative.box(
                class="flex flex-row items-center justify-between gap-2",
                [
                  gal_t("Drag & release", gal_caption_cls),
                  gal_t("v 0 px/s", "text-xs font-mono text-muted-foreground"),
                ],
              ),
              @UiNative.box(
                class="relative h-48 rounded-(--radius-panel) bg-canvas border border-border-soft overflow-hidden",
                [
                  @UiNative.box(
                    class="absolute inset-0 flex flex-row items-center justify-center",
                    [
                      @UiNative.box(
                        class="w-16 h-16 rounded-full border border-dashed border-border",
                        [],
                      ),
                    ],
                  ),
                  @UiNative.box(
                    class="absolute left-1/2 top-0 bottom-0 w-px bg-border-soft",
                    [],
                  ),
                  @UiNative.box(
                    class="absolute top-1/2 left-0 right-0 h-px bg-border-soft",
                    [],
                  ),
                  @UiNative.box(
                    class="absolute left-1/2 top-1/2 -ml-7 -mt-7 w-14 h-14 rounded-full bg-primary text-primary-foreground border-0 shadow-lg flex flex-row items-center justify-center",
                    [gal_t("◐", "text-lg font-bold text-primary-foreground")],
                  ),
                ],
              ),
              gal_p(
                "Throw the puck: it returns under the selected spring with the velocity you gave it (real-time integrator, interruptible).",
                "text-xs text-muted-foreground",
              ),
            ]),
          ]),
          @UiNative.box(class=panel + " gap-3 min-w-0", [
            @UiNative.box(
              class="flex flex-row items-center justify-between gap-2",
              [
                gal_t("Compiled CSS transition", gal_caption_cls),
                @UiNative.box(class="flex flex-row items-center gap-2", [
                  gal_t(
                    "transition-transform ease-spring-" + active,
                    "text-xs font-mono text-muted-foreground",
                  ),
                  gal_btn(
                    ctx,
                    dispatch_ref,
                    "Toggle",
                    size="sm",
                    on_press=GalleryToggleMotion,
                  ),
                ]),
              ],
            ),
            @UiNative.box(
              class="grid grid-cols-1 sm:grid-cols-12 gap-4 items-center",
              [
                @UiNative.box(
                  class="sm:col-span-7 relative h-14 rounded-full bg-canvas border border-border-soft",
                  [
                    @UiNative.box(
                      class="absolute top-1.5 left-1.5 w-11 h-11 rounded-full bg-primary shadow-md",
                      [],
                    ),
                  ],
                ),
                @UiNative.box(
                  class="sm:col-span-2 h-14 flex flex-row items-center justify-center",
                  [
                    @UiNative.box(
                      class="w-full h-12 rounded-(--radius-panel) bg-primary text-primary-foreground flex flex-row items-center justify-center shadow-sm",
                      [
                        gal_t(
                          "scale", "text-xs font-semibold text-primary-foreground",
                        ),
                      ],
                    ),
                  ],
                ),
                @UiNative.box(
                  class="sm:col-span-3 h-14 rounded-(--radius-panel) bg-canvas border border-border-soft flex flex-row items-center justify-center gap-2",
                  [
                    gal_t("↻", "inline-block text-base font-semibold"),
                    gal_t("rotate", "text-xs font-semibold"),
                  ],
                ),
              ],
            ),
          ]),
        ]),
      ]),
    ],
  )
}

///|
/// Web lines 1015-1087: Tabs, Accordion & Navigation.
fn gal_navigation(m : StudioModel) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let d = "text-sm text-muted-foreground"
  let seg_tabs = [
    (
      "overview", "Overview", "A segmented control: the pill is one element that travels between tabs.",
    ),
    (
      "tokens", "Tokens", "61 color tokens per appearance, 13 radii, 11 shadows, 3 durations, 5 springs.",
    ),
    (
      "activity", "Activity", "Theme saved 2 minutes ago · exported to HOLT yesterday.",
    ),
    (
      "settings", "Settings", "Change the spring in the Motion panel and click across these tabs.",
    ),
  ]
  let seg : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  let mut panel_title = "Overview"
  let mut panel_body = seg_tabs[0].2
  for t in seg_tabs {
    let on = t.0 == m.gallery_demo_tab
    if on {
      panel_title = t.1
      panel_body = t.2
    }
    seg.push(
      @UiNative.box(
        class=if on {
          "relative z-10 h-8 px-4 border-0 rounded-(--radius-control) bg-card shadow-sm flex flex-row items-center justify-center"
        } else {
          "relative z-10 h-8 px-4 bg-transparent border-0 rounded-(--radius-control) flex flex-row items-center justify-center"
        },
        on_press=GallerySetDemoTab(t.0),
        [
          gal_t(
            t.1,
            if on {
              "text-sm font-medium text-foreground"
            } else {
              "text-sm font-medium text-muted-foreground hover:text-foreground"
            },
          ),
        ],
      ),
    )
  }
  let line_tab = "relative h-10 px-1 bg-transparent border-0 flex flex-row items-center"
  let line_off = "text-sm font-medium text-muted-foreground hover:text-foreground"
  let faqs = [
    (
      "tokens", "How are on-colors chosen for solid fills?", "White unless the fill is genuinely light (OKLCH L ≥ 0.76) and APCA rates dark ink clearly better. If white misses the target, the fill is darkened in OKLCH instead of swapping to black text.",
    ),
    (
      "export", "What does the HOLT export contain?", "A complete DesignSystemSpec: light and dark tokens under HOLT names, spacing, radii, corner curve, border widths, fonts, type scale, shadows, durations, and springs.",
    ),
    (
      "pin", "Can I pin individual palette slots?", "Yes. Pin any of the 12 HOLT slots per appearance; pinned slots bypass the solver and show up in the audit as-is.",
    ),
  ]
  let acc : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for i = 0; i < faqs.length(); i = i + 1 {
    let (id, question, answer) = faqs[i]
    let open = m.gallery_accordion_open == id
    let item : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
      @UiNative.box(
        key="gal-faq-hdr-\{id}",
        class="w-full flex flex-row items-center justify-between gap-3 py-3.5 px-[6px] bg-transparent border-0 rounded-sm",
        on_press=GalleryToggleAccordion(id),
        [
          gal_t(
            question, "text-left text-sm font-medium text-foreground hover:text-text-accent",
          ),
          gal_t(
            "›",
            if open {
              "text-muted-foreground text-base leading-none rotate-90"
            } else {
              "text-muted-foreground text-base leading-none"
            },
          ),
        ],
      ),
    ]
    if open {
      item.push(
        @UiNative.paragraph(
          answer,
          key="gal-faq-body-\{id}",
          class="text-sm text-muted-foreground pb-4 max-w-prose",
        ),
      )
    }
    acc.push(
      @UiNative.box(
        key="gal-faq-\{id}",
        class=if i == faqs.length() - 1 {
          "border-b-0"
        } else {
          "border-b border-border-soft"
        },
        item,
      ),
    )
  }
  let page_btn = fn(
    text : String,
    page : Int32,
    kind : String,
  ) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
    let (cls, text_cls) = match kind {
      "current" =>
        (
          "bg-primary text-primary-foreground border-0", "text-sm font-semibold text-primary-foreground",
        )
      "edge" =>
        (
          "bg-transparent border border-border hover:bg-hover", "text-sm text-foreground",
        )
      _ => ("bg-transparent border-0 hover:bg-hover", "text-sm text-foreground")
    }
    @UiNative.box(
      class="w-8 h-8 rounded-(--radius-control) \{cls} flex flex-row items-center justify-center",
      on_press=GallerySetPage(page),
      [gal_t(text, text_cls)],
    )
  }
  let page = m.gallery_page
  let pages : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
    page_btn("‹", if page > 1 { page - 1 } else { 1 }, "edge"),
  ]
  for p in [1, 2, 3] {
    pages.push(
      page_btn(p.to_string(), p, if p == page { "current" } else { "page" }),
    )
  }
  pages.push(page_btn("›", if page < 3 { page + 1 } else { 3 }, "edge"))
  @UiNative.box(class=gal_section_cls, [
    gal_head(
      "Structure",
      "Tabs, Accordion & Navigation",
      [
        (
          "Sliding indicators measure their target and animate with a spring; the accordion animates intrinsic height with grid rows.",
          d,
        ),
      ],
      [],
    ),
    @UiNative.box(class="flex flex-col gap-3", [
      @UiNative.box(
        class="relative inline-flex flex-row flex-wrap max-w-full self-start p-1 rounded-(--radius-control) bg-panel border border-border-soft",
        seg,
      ),
      @UiNative.box(
        class="p-4 rounded-(--radius-panel) bg-panel border border-border-soft min-h-24",
        [
          @UiNative.box(class="flex flex-col gap-1.5", [
            gal_t(panel_title, "text-sm font-semibold"),
            gal_p(panel_body, "text-sm text-muted-foreground"),
          ]),
        ],
      ),
    ]),
    @UiNative.box(class="flex flex-col", [
      @UiNative.box(
        class=if m.viewport_w < 900.0 {
          "relative flex flex-row flex-wrap gap-3 border-b border-border"
        } else {
          "relative flex flex-row gap-6 border-b border-border"
        },
        [
          @UiNative.box(class=line_tab, [
            gal_t("Threads", "text-sm font-medium text-foreground"),
            @UiNative.box(
              class="absolute -bottom-px left-0 right-0 h-0.5 rounded-full bg-primary",
              [],
            ),
          ]),
          @UiNative.box(class=line_tab, [
            gal_t("Pull requests", line_off),
            @UiNative.box(
              class="ml-2 inline-flex flex-row items-center h-5 px-1.5 rounded-full bg-panel",
              [gal_t("12", "text-xs font-mono text-muted-foreground")],
            ),
          ]),
          @UiNative.box(class=line_tab, [gal_t("Deployments", line_off)]),
        ],
      ),
    ]),
    @UiNative.box(class="flex flex-col", acc),
    @UiNative.box(
      class="flex flex-row flex-wrap items-center justify-between gap-3",
      [
        @UiNative.box(class="flex flex-row items-center gap-1.5", [
          gal_t("holt", "text-sm text-muted-foreground hover:text-foreground"),
          gal_t("/", "text-sm text-muted-foreground"),
          gal_t(
            "design-system", "text-sm text-muted-foreground hover:text-foreground",
          ),
          gal_t("/", "text-sm text-muted-foreground"),
          gal_t("tokens", "text-sm text-foreground font-medium"),
        ]),
        @UiNative.box(class="inline-flex flex-row items-center gap-1", pages),
      ],
    ),
  ])
}

///|
/// Web lines 1090-1180: Overlays & Feedback (popover / menu / tooltip rest closed).
fn[PProps] gal_overlays(
  ctx : @Ui.ViewCtx[PProps],
  m : StudioModel,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let d = "text-sm text-muted-foreground"
  let progress = m.gallery_slider.round().to_int()
  let alerts = [
    (
      "deploy", "success", "Deploy succeeded.", "All 73 color and motion tests passed.",
    ),
    (
      "gamut", "warning", "Gamut clipping.", "Chroma was tapered to stay inside sRGB.",
    ),
    (
      "contrast", "destructive", "Contrast below target.", "A pinned slot bypasses the solver.",
    ),
    (
      "springs", "info", "New spring tokens.", "DesignSystemSpec JSON now round-trips springs.",
    ),
  ]
  let alert_nodes : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = []
  for al in alerts {
    let (id, tone, title, body) = al
    if m.gallery_dismissed_alerts.get(id).unwrap_or(false) {
      continue
    }
    alert_nodes.push(
      @UiNative.box(
        key="gal-alert-\{id}",
        class="flex flex-row items-start gap-3 p-3.5 rounded-(--radius-panel) bg-\{tone}-soft border border-\{tone}",
        [
          @UiNative.box(
            class="mt-1.5 w-2 h-2 rounded-full bg-\{tone} shrink-0",
            [],
          ),
          gal_rich("flex-1 min-w-0", [
            (title + " ", "text-sm font-semibold"),
            (body, "text-sm text-muted-foreground"),
          ]),
          @UiNative.box(
            class="w-6 h-6 rounded-sm bg-transparent border-0 hover:bg-hover shrink-0 flex flex-row items-center justify-center",
            on_press=GalleryDismissAlert(id),
            [
              gal_t(
                "✕", "text-sm text-muted-foreground hover:text-foreground",
              ),
            ],
          ),
        ],
      ),
    )
  }
  @UiNative.box(class=gal_section_cls, [
    gal_head(
      "Layers",
      "Overlays & Feedback",
      [
        (
          "Popover, menu, dialog, and toasts enter on springs and leave on a short fade. Open them — they are real.",
          d,
        ),
      ],
      [],
    ),
    @UiNative.box(class="flex flex-row flex-wrap items-center gap-2.5", [
      @UiNative.box(class="relative", [
        gal_btn(
          ctx,
          m.dispatch_ref,
          "Popover",
          tone="secondary",
          on_press=GalleryShowToast(
            "Popover", "Anchored popover surface previewed",
          ),
        ),
      ]),
      @UiNative.box(class="relative", [
        gal_btn(
          ctx,
          m.dispatch_ref,
          "Menu ▾",
          tone="secondary",
          on_press=GalleryShowToast("Menu", "Action menu options ready"),
        ),
      ]),
      @UiNative.box(class="relative inline-flex flex-row", [
        gal_btn(
          ctx,
          m.dispatch_ref,
          "Tooltip",
          tone="outline",
          on_press=GalleryShowToast(
            "Tooltip", "Shortcuts and contextual hints active",
          ),
        ),
      ]),
      gal_btn(
        ctx,
        m.dispatch_ref,
        "Open dialog",
        on_press=GallerySetDialogOpen(true),
        testid="gallery-open-dialog-btn",
      ),
    ]),
    @UiNative.box(class="flex flex-row flex-wrap items-center gap-2.5", [
      gal_t("Toasts", gal_caption_cls),
      gal_btn(
        ctx,
        m.dispatch_ref,
        "Success",
        tone="success",
        size="sm",
        on_press=GalleryShowToast("Success", "Theme exported to HOLT"),
      ),
      gal_btn(
        ctx,
        m.dispatch_ref,
        "Error",
        tone="destructive",
        size="sm",
        on_press=GalleryShowToast(
          "Error", "Publish failed — registry unreachable",
        ),
      ),
      gal_btn(
        ctx,
        m.dispatch_ref,
        "Info",
        tone="info",
        size="sm",
        on_press=GalleryShowToast("Info", "3 tokens changed since last save"),
      ),
    ]),
    @UiNative.box(class="flex flex-col gap-2", [
      @UiNative.box(class="flex flex-row items-center justify-between gap-3", [
        gal_t("Uploading design-system.json", "text-sm font-medium"),
        @UiNative.box(class="flex flex-row items-center gap-3", [
          gal_t(
            "\{progress}%",
            "font-mono text-xs text-muted-foreground tabular-nums",
          ),
          gal_btn(
            ctx,
            m.dispatch_ref,
            "Simulate",
            tone="ghost",
            size="sm",
            on_press=GallerySimulateProgress,
          ),
        ]),
      ]),
      @UiNative.box(
        class="h-2 rounded-full bg-panel border border-border-soft overflow-hidden",
        [
          @UiNative.box(
            class="h-full w-[\{progress}%] rounded-full bg-primary",
            [],
          ),
        ],
      ),
    ]),
    @UiNative.box(class="flex flex-col", alert_nodes),
    @UiNative.box(class="flex flex-row items-center justify-between gap-3", [
      @UiNative.box(class="flex flex-row items-center gap-3 flex-1 min-w-0", [
        @UiNative.box(class="w-10 h-10 rounded-full bg-raised shrink-0", []),
        @UiNative.box(class="flex-1 flex flex-col gap-2 min-w-0", [
          @UiNative.box(class="h-3 w-2/3 rounded-full bg-raised", []),
          @UiNative.box(class="h-3 w-1/3 rounded-full bg-raised", []),
        ]),
      ]),
      gal_btn(
        ctx,
        m.dispatch_ref,
        "Restore alerts",
        tone="ghost",
        size="sm",
        on_press=GalleryRestoreAlerts,
      ),
    ]),
  ])
}

///|
/// Web lines 1184-1218: the three hover-lift cards.
fn[PProps] gal_cards(
  ctx : @Ui.ViewCtx[PProps],
  dispatch_ref : Ref[(StudioMsg) -> Unit],
  narrow~ : Bool = false,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let card = "p-6 rounded-(--radius-card) bg-card [backdrop-filter:var(--surface-backdrop)] text-card-foreground border border-border shadow-(--shadow-card) hover:shadow-lg hover:-translate-y-1 flex flex-col min-w-0"
  let feature = fn(text : String) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
    @UiNative.box(class="flex flex-row items-center gap-2.5", [
      @UiNative.box(
        class="w-4 h-4 rounded-full bg-success text-success-foreground inline-flex flex-row items-center justify-center shrink-0",
        [
          gal_t(
            "✓", "text-[10px] leading-none font-bold text-success-foreground max-h-full",
          ),
        ],
      ),
      gal_t(text, "text-sm"),
    ])
  }
  let avatar = fn(
    text : String,
    cls : String,
    fg : String,
  ) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
    @UiNative.box(
      class="w-7 h-7 rounded-full \{cls} border-2 border-card inline-flex flex-row items-center justify-center",
      [gal_t(text, "text-[10px] font-bold \{fg}")],
    )
  }
  // Web: <svg viewBox="0 0 240 64"> trend polyline + 12% area fill, rendered on `UiCanvas` (`HDB1`).
  let grid_cls = if narrow {
    "grid grid-cols-1 gap-6"
  } else {
    "grid grid-cols-1 md:grid-cols-3 gap-6"
  }
  @UiNative.box(class=grid_cls, [
    @UiNative.box(class=card + " gap-4", [
      @UiNative.box(class="flex flex-row items-center justify-between gap-2", [
        gal_t("Team plan", "text-sm font-semibold"),
        @UiNative.box(
          class="inline-flex flex-row items-center h-6 px-2.5 rounded-full bg-accent text-text-accent",
          [gal_t("Popular", "text-xs font-semibold text-text-accent")],
        ),
      ]),
      @UiNative.box(class="flex flex-row items-baseline gap-1.5", [
        gal_t(
          "$24", "text-4xl font-semibold tracking-tight font-display tabular-nums",
        ),
        gal_t("/ seat / month", "text-sm text-muted-foreground"),
      ]),
      @UiNative.box(class="flex flex-col gap-2", [
        feature("Unlimited design systems"),
        feature("HOLT + Tailwind v4 export"),
        feature("WCAG + APCA audit history"),
      ]),
      @UiNative.box(class="w-full mt-auto flex flex-col", [
        gal_btn(
          ctx,
          dispatch_ref,
          "Start 14-day trial →",
          on_press=GalleryShowToast("Trial", "Started 14-day Pro trial"),
        ),
      ]),
    ]),
    @UiNative.box(class=card + " gap-4", [
      @UiNative.box(class="flex flex-row items-center gap-3", [
        @UiNative.box(
          class="w-11 h-11 rounded-full bg-primary text-primary-foreground inline-flex flex-row items-center justify-center shrink-0",
          [gal_t("ML", "text-base font-semibold text-primary-foreground")],
        ),
        @UiNative.box(class="flex flex-col min-w-0", [
          gal_t("Mara Lindqvist", "text-sm font-semibold truncate"),
          gal_t(
            "Design systems · HOLT", "text-xs text-muted-foreground truncate",
          ),
        ]),
        @UiNative.box(
          class="ml-auto inline-flex flex-row items-center gap-1.5 h-6 px-2.5 rounded-full bg-success-soft border border-success",
          [
            @UiNative.box(class="w-1.5 h-1.5 rounded-full bg-success", []),
            gal_t("Online", "text-xs font-medium"),
          ],
        ),
      ]),
      gal_p(
        "Reviewing the motion tokens for the migration branch. Springs feel right at ζ 0.70.",
        "text-sm text-muted-foreground",
      ),
      @UiNative.box(
        class="flex flex-row items-center justify-between gap-3 mt-auto",
        [
          @UiNative.box(class="flex flex-row items-center -space-x-2", [
            avatar("AL", "bg-info text-info-foreground", "text-info-foreground"),
            avatar(
              "MJ", "bg-success text-success-foreground", "text-success-foreground",
            ),
            avatar(
              "RS", "bg-warning text-warning-foreground", "text-warning-foreground",
            ),
            avatar("+4", "bg-raised text-foreground", "text-foreground"),
          ]),
          gal_btn(
            ctx,
            dispatch_ref,
            "Message",
            tone="secondary",
            size="sm",
            on_press=SetTab(Showcase),
          ),
        ],
      ),
    ]),
    @UiNative.box(class=card + " gap-3", [
      @UiNative.box(class="flex flex-row items-center justify-between gap-2", [
        gal_t("Audit pass rate", "text-sm text-muted-foreground"),
        @UiNative.box(
          class="inline-flex flex-row items-center h-6 px-2 rounded-full bg-success-soft border border-success",
          [gal_t("+4.2%", "text-xs font-semibold")],
        ),
      ]),
      gal_t(
        "98.6%", "text-4xl font-semibold tracking-tight font-display tabular-nums",
      ),
      @UiNative.box(class="w-full h-16 flex flex-row justify-center", [
        @UiNative.box(class="relative w-full max-w-[240px] h-16", [
          @UiNative.with_class(
            @UiNative.canvas_view(
              key=GALLERY_SPARK_CANVAS_TESTID,
              testid=GALLERY_SPARK_CANVAS_TESTID,
            ),
            "absolute inset-0 w-full h-full",
          ),
        ]),
      ]),
      @UiNative.box(class="flex flex-row items-center justify-between", [
        gal_t("12 pairs · AA", "text-xs text-muted-foreground font-mono"),
        gal_t("last 30 days", "text-xs text-muted-foreground font-mono"),
      ]),
    ]),
  ])
}

///|
/// Web lines 1221-1246 + renderTable(): Data Table. Rows are the Web's six
/// invoices sorted by issue date (descending); the second tuple field is the
/// selection key stored in the model (legacy ids kept for `invoice-row-*` testids).
fn[PProps] gal_table(
  ctx : @Ui.ViewCtx[PProps],
  m : StudioModel,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let d = "text-sm text-muted-foreground"
  let invoices = [
    ("INV-2041", "INV-2041", "Northwind Labs", "paid", "2026-12-02", 482000),
    (
      "INV-2040", "INV-2042", "Halcyon Robotics", "pending", "2026-11-28", 1265050,
    ),
    ("INV-2039", "INV-2044", "Juniper & Pine", "overdue", "2026-11-14", 98000),
    ("INV-2038", "INV-2043", "Atlas Freight", "paid", "2026-11-09", 731025),
    ("INV-2037", "INV-2045", "Lumen Health", "draft", "2026-11-03", 214500),
    ("INV-2036", "INV-2046", "Quill Studio", "paid", "2026-10-27", 56000),
  ]
  let narrow = m.viewport_w < 900.0
  let cols = if narrow {
    "grid grid-cols-[28px_1fr_1fr_auto]"
  } else {
    "grid grid-cols-[32px_154fr_230fr_180fr_163fr_182fr]"
  }
  let q = m.gallery_table_filter.trim().to_lower()
  let visible : Array[(String, String, String, String, String, Int32)] = []
  let mut picked = 0
  let mut total = 0
  for inv in invoices {
    if m.gallery_selected_invoices.get(inv.1).unwrap_or(false) {
      picked += 1
      total += inv.5
    }
    if q.is_empty() ||
      (inv.0 + " " + inv.2 + " " + inv.3).to_lower().contains(q) {
      visible.push(inv)
    }
  }
  let mut all = visible.length() > 0
  for inv in visible {
    if !m.gallery_selected_invoices.get(inv.1).unwrap_or(false) {
      all = false
    }
  }
  let th = if narrow {
    "py-2 px-2 border-b border-border flex flex-row items-center min-w-0"
  } else {
    "py-2.5 px-3 border-b border-border flex flex-row items-center"
  }
  let head_btn = fn(
    label : String,
    on : Bool,
    right : Bool,
  ) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
    let fg = if on {
      "text-foreground"
    } else {
      "text-muted-foreground hover:text-foreground"
    }
    let text = "font-semibold text-xs uppercase tracking-wider whitespace-nowrap \{fg}"
    @UiNative.box(class=if right { th + " justify-end" } else { th }, [
      @UiNative.box(
        class="inline-flex flex-row items-center gap-1 min-h-5 bg-transparent border-0 p-0",
        [gal_t(label, text), gal_t(if on { "↓" } else { "↕" }, text)],
      ),
    ])
  }
  let hdr_cells : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
    @UiNative.box(
      class="py-2.5 pl-3 pr-0 border-b border-border w-8 flex flex-row items-center",
      [gal_check_mark(all)],
    ),
    head_btn("Invoice", false, false),
    head_btn("Customer", false, false),
  ]
  if !narrow {
    hdr_cells.push(head_btn("Status", false, false))
    hdr_cells.push(head_btn("Issued", true, false))
  }
  hdr_cells.push(head_btn("Amount", false, true))
  let rows : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
    @UiNative.box(key="gal-inv-hdr", class=cols + " bg-panel", hdr_cells),
  ]
  for i = 0; i < visible.length(); i = i + 1 {
    let (id, key, customer, status, date, cents) = visible[i]
    let on = m.gallery_selected_invoices.get(key).unwrap_or(false)
    let (tone, status_label) = match status {
      "paid" => ("success", "Paid")
      "pending" => ("warning", "Pending")
      "overdue" => ("destructive", "Overdue")
      _ => ("info", "Draft")
    }
    let border = if i == visible.length() - 1 {
      "border-b-0"
    } else {
      "border-b border-border-soft"
    }
    let bg = if on { "bg-accent" } else { "hover:bg-hover" }
    let td = if narrow {
      "py-2.5 px-2 flex flex-row items-center min-w-0"
    } else {
      "py-3 px-3 flex flex-row items-center"
    }
    let row_cells : Array[@Ui.ViewNode[StudioMsg, @Ui.NoEnv]] = [
      @UiNative.box(class="py-3 pl-3 pr-0 w-8 flex flex-row items-center", [
        gal_check_mark(on),
      ]),
      @UiNative.box(class=td, [
        gal_t(id, "text-sm font-mono font-medium whitespace-nowrap"),
      ]),
      @UiNative.box(class=td, [gal_t(customer, "text-sm truncate")]),
    ]
    if !narrow {
      row_cells.push(
        @UiNative.box(class=td, [gal_status(ctx, status_label, tone)]),
      )
      row_cells.push(
        @UiNative.box(class=td, [gal_t(date, "text-sm text-muted-foreground")]),
      )
    }
    row_cells.push(
      @UiNative.box(class=td + " justify-end", [
        gal_t(
          gal_money(cents),
          "text-sm font-mono font-medium text-right tabular-nums whitespace-nowrap",
        ),
      ]),
    )
    rows.push(
      @UiNative.box(
        key="gal-inv-\{key}",
        class="\{cols} \{border} \{bg}",
        on_press=GalleryToggleInvoice(key),
        testid="invoice-row-\{key}",
        row_cells,
      ),
    )
  }
  if visible.length() == 0 {
    rows.push(
      @UiNative.box(
        key="gal-inv-empty",
        class="py-8 px-3 flex flex-row justify-center",
        [
          gal_t(
            "No invoice matches “\{m.gallery_table_filter}”.",
            "text-center text-sm text-muted-foreground",
          ),
        ],
      ),
    )
  }
  @UiNative.box(class=gal_section_cls, [
    gal_head(
      "Data",
      "Data Table",
      [
        (
          "Sort by any column, filter, and select rows. Selection state, zebra hover, and status pills all read from your tokens.",
          d,
        ),
      ],
      [
        @UiNative.box(class="flex flex-row flex-wrap items-center gap-2", [
          @UiNative.text_field(
            value=m.gallery_table_filter,
            on_edit=fn(v) { GallerySetTableFilter(v) },
            placeholder="Filter invoices…",
            class="h-9 w-56 px-3 rounded-(--radius-control) bg-field text-foreground border border-input text-sm outline-none placeholder:text-muted-foreground shadow-(--shadow-field) focus:shadow-(--shadow-field-focus) focus:border-field-active",
            testid="gallery-table-filter",
          ),
          gal_btn(
            ctx,
            m.dispatch_ref,
            "Export CSV",
            on_press=GalleryShowToast("Success", "Exported 6 invoices"),
          ),
        ]),
      ],
    ),
    @UiNative.box(
      class="overflow-hidden rounded-(--radius-panel) border border-border",
      [@UiNative.box(class="w-full flex flex-col", rows)],
    ),
    @UiNative.box(
      class="flex flex-row flex-wrap items-center justify-between gap-3",
      [
        gal_t(
          "\{picked} of \{invoices.length()} selected",
          "text-sm text-muted-foreground",
        ),
        gal_t(
          gal_money(total),
          "text-sm text-muted-foreground font-mono tabular-nums",
        ),
      ],
    ),
  ])
}

///|
fn render_gallery_tab(
  ctx : @Ui.ViewCtx[GalleryTabProps],
  m : StudioModel,
) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  let snap = m.snapshot
  @UiNative.box(
    class="relative flex flex-col gap-6 font-sans",
    testid="tab-content-gallery",
    [
      preview_canvas("gallery"),
      ctx.child_on(
        gal_hero_comp,
        { model: m, },
        on_emit=forward_msg,
        key="gal-hero",
      ),
      @UiNative.box(
        key="gal-row-1",
        class="grid grid-cols-1 xl:grid-cols-2 gap-6",
        [
          ctx.child_on(
            gal_buttons_comp,
            {
              snapshot: snap,
              dispatch_ref: m.dispatch_ref,
              narrow: m.viewport_w < 900.0,
            },
            on_emit=forward_msg,
            key="gal-buttons",
          ),
          ctx.child_on(
            gal_forms_comp,
            { model: m, },
            on_emit=forward_msg,
            key="gal-forms",
          ),
        ],
      ),
      ctx.child_on(
        gal_typography_comp,
        { model: m, },
        on_emit=forward_msg,
        key="gal-typography",
      ),
      @UiNative.box(
        key="gal-row-2",
        class="grid grid-cols-1 xl:grid-cols-2 gap-6",
        [
          ctx.child_on(
            gal_elevation_comp,
            { model: m, },
            on_emit=forward_msg,
            key="gal-elevation",
          ),
          ctx.child_on(
            gal_shape_comp,
            { model: m, },
            on_emit=forward_msg,
            key="gal-shape",
          ),
        ],
      ),
      ctx.child_on(
        gal_motion_comp,
        {
          snapshot: snap,
          dispatch_ref: m.dispatch_ref,
          narrow: m.viewport_w < 900.0,
        },
        on_emit=forward_msg,
        key="gal-motion",
      ),
      @UiNative.box(
        key="gal-row-3",
        class="grid grid-cols-1 xl:grid-cols-2 gap-6",
        [
          ctx.child_on(
            gal_navigation_comp,
            { model: m, },
            on_emit=forward_msg,
            key="gal-navigation",
          ),
          ctx.child_on(
            gal_overlays_comp,
            { model: m, },
            on_emit=forward_msg,
            key="gal-overlays",
          ),
        ],
      ),
      ctx.child_on(
        gal_cards_comp,
        {
          snapshot: snap,
          dispatch_ref: m.dispatch_ref,
          narrow: m.viewport_w < 900.0,
        },
        on_emit=forward_msg,
        key="gal-cards",
      ),
      ctx.child_on(
        gal_table_comp,
        { model: m, },
        on_emit=forward_msg,
        key="gal-table",
      ),
      preview_texture("gallery"),
    ],
  )
}

///|
/// Web: `<div aria-hidden class="pointer-events-none absolute -inset-3 -z-10
/// [overflow:clip] rounded-(--radius-card)"><div class="sticky top-0 h-screen
/// [background-image:var(--canvas-image)]"></div></div>`. The sticky,
/// viewport-high inner box is `background-attachment: fixed` natively; first
/// child, so it paints under the sections.
fn preview_canvas(scope : String) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(
    testid="\{scope}-canvas",
    class="pointer-events-none absolute -inset-3 overflow-hidden rounded-(--radius-card) [background-image:var(--canvas-image)] [background-attachment:fixed]",
    [],
  )
}

///|
/// Web: `<div aria-hidden class="pointer-events-none absolute -inset-3 z-10
/// [background-image:var(--texture-image)] [background-size:var(--texture-size)]
/// [opacity:var(--texture-opacity)] [mix-blend-mode:var(--texture-blend)]">`.
/// Last child, so it paints over the sections without taking their clicks.
fn preview_texture(scope : String) -> @Ui.ViewNode[StudioMsg, @Ui.NoEnv] {
  @UiNative.box(
    testid="\{scope}-texture",
    class="pointer-events-none absolute -inset-3 [background-image:var(--texture-image)] [background-size:var(--texture-size)] [opacity:var(--texture-opacity)] [mix-blend-mode:var(--texture-blend)]",
    [],
  )
}
