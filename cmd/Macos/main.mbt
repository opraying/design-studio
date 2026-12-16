///|
/// Native macOS AppKit runner for Design System Studio (`UiAppKit` + `UiNative` + `UiKit`).
/// Supports `--preset <id>`, `--tab <scales|gallery|showcase>`, `--showcase <agent|dashboard>`,
/// `--scroll-y <px>`, `--sidebar-scroll-y <px>`, `--screenshot <png>`,
/// `--devtools-ws <port>`, `--devtools-ws-host <host>` (default `0.0.0.0`),
/// and `--smoke` / `--smoke-test` for headless CI & visual QA verification.

///|
fn assert_cond(cond : Bool, msg : String) -> Unit {
  if !cond {
    abort("STUDIO MACOS SMOKE FAILED: " + msg)
  }
}

///|
fn subview_index(parent : @AppKit.NSView, target : @AppKit.NSView) -> Int32 {
  let subs = parent.subviews()
  for i in 0..<subs.len() {
    let opt_v : @AppKit.NSView? = subs.get_as(i)
    if opt_v == Some(target) {
      return i
    }
  }
  -1
}

///|
fn find_text_field_view(wrapper : @AppKit.NSView) -> @AppKit.NSView? {
  let subs = wrapper.subviews()
  for i in 0..<subs.len() {
    let opt_v : @AppKit.NSView? = subs.get_as(i)
    match opt_v {
      Some(v) =>
        match @AppKit.NSTextField::cast(v) {
          Some(tf) => return Some(tf.as_nsview())
          None => ()
        }
      None => ()
    }
  }
  None
}

///|
fn make_smoke_mouse_event(
  ty : @AppKit.NSEventType,
  loc : @CoreFoundation.CGPoint,
  timestamp : Double,
  win : @AppKit.NSWindow,
) -> @AppKit.NSEvent {
  @AppKit.NSEvent::mouse_event_with_type(
    ty,
    location=loc,
    modifier_flags=@Objc2Runtime.Bitflags::empty(),
    timestamp~,
    window_number=win.window_number(),
    context=None,
    event_number=0L,
    click_count=1L,
    pressure=1.0,
  ).unwrap()
}

///|
fn view_point_in_window(
  view : @AppKit.NSView,
  x : Double,
  y : Double,
) -> @CoreFoundation.CGPoint {
  view.convert_point_to_view(@CoreFoundation.CGPoint::new(x, y))
}

///|
fn collect_live_nodes(
  node : @UiHost.HostNode[Int32],
  out : Array[@UiHost.HostNode[Int32]],
) -> Unit {
  out.push(node)
  for c in node.children {
    collect_live_nodes(c, out)
  }
}

///|
fn run_wave42_smoke_checks(
  surface : @UiAppKit.AppKitSurface,
  root : @UiNativeReconciler.MountedNativeRoot[
    Int32,
    @StudioApp.StudioModel,
    @StudioApp.StudioMsg,
  ],
  sheet_dirty : Ref[Bool],
) -> Unit {
  let win = surface.window()
  let cv = win.content_view().unwrap()
  let session = root.session()

  // Ensure Gallery tab is active and scrolled so Buttons & Badges + Form Controls are on-screen.
  assert_cond(
    root.model().active_tab == @StudioApp.StudioTab::Gallery,
    "wave42 checks expect Gallery tab active",
  )
  ignore(surface.scroll_testid("workspace-scroll", 0.0, 260.0))
  win.display_if_needed()

  // ── Fix 1: Z-order stacking-context propagation + O(1) overflow hit-test ──
  let forms_grid_v = surface
    .view_of(surface.node_by_testid("gal-forms-inputs").unwrap())
    .unwrap()
  let region_cell_v = surface
    .view_of(surface.node_by_testid("gal-region-cell").unwrap())
    .unwrap()
  let apikey_cell_v = surface
    .view_of(surface.node_by_testid("gal-apikey-cell").unwrap())
    .unwrap()
  assert_cond(
    subview_index(forms_grid_v, region_cell_v) <
    subview_index(forms_grid_v, apikey_cell_v),
    "Fix 1: region cell should start behind API key cell before dropdown opens",
  )
  assert_cond(
    surface.click_through_window_testid("gallery-region-select"),
    "Fix 1: failed to click gallery-region-select",
  )
  assert_cond(
    root.model().gallery_region_open &&
    surface.node_by_testid("gal-region-menu") is Some(_),
    "Fix 1: gal-region-menu did not open",
  )
  win.display_if_needed()
  assert_cond(
    subview_index(forms_grid_v, region_cell_v) >
    subview_index(forms_grid_v, apikey_cell_v),
    "Fix 1: region cell was NOT elevated above API key cell when gal-region-menu opened",
  )
  let menu_v = surface
    .view_of(surface.node_by_testid("gal-region-menu").unwrap())
    .unwrap()
  let apikey_v = surface
    .view_of(surface.node_by_testid("gallery-apikey-input").unwrap())
    .unwrap()
  let menu_win_r = menu_v.convert_rect_to_view(menu_v.bounds())
  let apikey_win_r = apikey_v.convert_rect_to_view(apikey_v.bounds())
  let ov_left = menu_win_r.origin.x.max(apikey_win_r.origin.x)
  let ov_right = (menu_win_r.origin.x + menu_win_r.size.width).min(
    apikey_win_r.origin.x + apikey_win_r.size.width,
  )
  let ov_bot = menu_win_r.origin.y.max(apikey_win_r.origin.y)
  let ov_top = (menu_win_r.origin.y + menu_win_r.size.height).min(
    apikey_win_r.origin.y + apikey_win_r.size.height,
  )
  assert_cond(
    ov_right > ov_left + 4.0 && ov_top > ov_bot + 4.0,
    "Fix 1: expected gal-region-menu and gallery-apikey-input rects to overlap",
  )
  let overlap_win_pt = @CoreFoundation.CGPoint::new(
    (ov_left + ov_right) / 2.0,
    (ov_bot + ov_top) / 2.0,
  )
  let hit_open = cv.hit_test(cv.convert_point_from_view(overlap_win_pt))
  match hit_open {
    Some(hv) => {
      assert_cond(
        hv.is_descendant_of(menu_v),
        "Fix 1: hit_test at overlap point did not land inside gal-region-menu",
      )
      assert_cond(
        !hv.is_descendant_of(apikey_cell_v),
        "Fix 1: hit_test at overlap point fell through to API key cell",
      )
    }
    None => abort("STUDIO MACOS SMOKE FAILED: Fix 1: hit_test returned None")
  }
  assert_cond(
    surface.click_through_window_testid("gallery-region-option-eu-west"),
    "Fix 1: failed to click eu-west option through window",
  )
  assert_cond(
    root.model().gallery_region == "eu-west" &&
    !root.model().gallery_region_open,
    "Fix 1: clicking eu-west option did not select eu-west and close menu",
  )
  assert_cond(
    subview_index(forms_grid_v, region_cell_v) <
    subview_index(forms_grid_v, apikey_cell_v),
    "Fix 1: region cell z-order did not restore after closing dropdown",
  )

  // ── Fix 2: Drag +250px down off gallery-primary-btn emits 0 click & 0 hover bounce ──
  root.send(@StudioApp.ClearToast)
  root.flush()
  assert_cond(
    root.model().toast_text.is_empty() &&
    surface.node_by_testid("studio-toast") is None,
    "Fix 2: failed to clear studio-toast before drag test",
  )
  ignore(surface.scroll_testid("workspace-scroll", 0.0, 220.0))
  win.display_if_needed()
  let pbtn_hid = surface.node_by_testid("gallery-primary-btn").unwrap()
  let pbtn_sid = session.find_node_by_testid("gallery-primary-btn").unwrap()
  let pbtn_v = surface.view_of(pbtn_hid).unwrap()
  let pbtn_host = session.get_node(pbtn_sid).unwrap()
  let pbtn_b = pbtn_v.bounds()
  let w_btn = view_point_in_window(
    pbtn_v,
    pbtn_b.size.width / 2.0,
    pbtn_b.size.height / 2.0,
  )
  // Deliver a real NSTrackingArea mouseEntered event so both AppKitSurface.is_hovered
  // and HostNode.hovered are genuinely active before the press+drag-out sequence.
  let enter_ev = @AppKit.NSEvent::enter_exit_event_with_type(
    @AppKit.NSEventType::mouse_entered(),
    location=w_btn,
    modifier_flags=@Objc2Runtime.Bitflags::empty(),
    timestamp=9.99,
    window_number=win.window_number(),
    context=None,
    event_number=0L,
    tracking_number=0L,
    user_data=b"",
  ).unwrap()
  let enter_sel = @Objc2Runtime.sel_register(b"mouseEntered:")
  let tas = pbtn_v.tracking_areas()
  for idx in 0..<tas.len() {
    let opt_ta : @AppKit.NSTrackingArea? = tas.get_as(idx)
    match opt_ta {
      Some(ta) =>
        match ta.owner() {
          Some(owner) =>
            if owner.responds_to_selector(enter_sel) {
              @AppKit.NSResponder::from_object(owner.as_object()).mouse_entered(
                enter_ev,
              )
            }
          None => ()
        }
      None => ()
    }
  }
  assert_cond(pbtn_host.hovered, "Fix 2: expected gallery-primary-btn hovered")
  let w_drag_250 = @CoreFoundation.CGPoint::new(w_btn.x, w_btn.y - 250.0)
  let hit_btn = cv.hit_test(cv.convert_point_from_view(w_btn)).unwrap()
  assert_cond(
    hit_btn.is_descendant_of(pbtn_v),
    "Fix 2: hit_test at gallery-primary-btn center did not hit button",
  )
  hit_btn
  .as_nsresponder()
  .mouse_down(
    make_smoke_mouse_event(
      @AppKit.NSEventType::left_mouse_down(),
      w_btn,
      10.0,
      win,
    ),
  )
  assert_cond(
    pbtn_host.pressed,
    "Fix 2: gallery-primary-btn should be pressed after mouseDown",
  )
  hit_btn
  .as_nsresponder()
  .mouse_dragged(
    make_smoke_mouse_event(
      @AppKit.NSEventType::left_mouse_dragged(),
      w_drag_250,
      10.016,
      win,
    ),
  )
  assert_cond(
    !pbtn_host.pressed && !pbtn_host.hovered,
    "Fix 2: dragging +250px down did not clear pressed and hovered state",
  )
  hit_btn
  .as_nsresponder()
  .mouse_up(
    make_smoke_mouse_event(
      @AppKit.NSEventType::left_mouse_up(),
      w_drag_250,
      10.032,
      win,
    ),
  )
  assert_cond(
    root.model().toast_text.is_empty() &&
    surface.node_by_testid("studio-toast") is None,
    "Fix 2: drag-down +250px release erroneously triggered gallery-primary-btn click",
  )
  assert_cond(
    !pbtn_host.pressed && !pbtn_host.hovered,
    "Fix 2: gallery-primary-btn remained pressed or hovered after drag-out release",
  )

  // ── Fix 3: Tab / Shift+Tab key-view loop & Form Controls NSAccessibility ──
  let ws_hid = surface.node_by_testid("gallery-input").unwrap()
  let email_hid = surface.node_by_testid("gallery-email-input").unwrap()
  let apikey_hid = surface.node_by_testid("gallery-apikey-input").unwrap()
  let ws_sid = session.find_node_by_testid("gallery-input").unwrap()
  let email_sid = session.find_node_by_testid("gallery-email-input").unwrap()
  let ws_tf = find_text_field_view(surface.view_of(ws_hid).unwrap()).unwrap()
  let email_tf = find_text_field_view(surface.view_of(email_hid).unwrap()).unwrap()
  let apikey_tf = find_text_field_view(surface.view_of(apikey_hid).unwrap()).unwrap()
  let ws_ax = @AppKit.NSAccessibility::from_object(ws_tf.as_object())
  let email_ax = @AppKit.NSAccessibility::from_object(email_tf.as_object())
  let apikey_ax = @AppKit.NSAccessibility::from_object(apikey_tf.as_object())
  assert_cond(
    ws_ax.accessibility_label() == Some("Workspace name") &&
    ws_ax.is_accessibility_enabled(),
    "Fix 3: Workspace name accessibility label/enabled mismatch",
  )
  assert_cond(
    email_ax.accessibility_label() == Some("Email") &&
    email_ax.is_accessibility_enabled(),
    "Fix 3: Email accessibility label/enabled mismatch",
  )
  assert_cond(
    apikey_ax.accessibility_label() == Some("API key") &&
    !apikey_ax.is_accessibility_enabled(),
    "Fix 3: API key accessibility label/disabled mismatch",
  )
  assert_cond(
    !apikey_tf.can_become_key_view(),
    "Fix 3: disabled API key should not be a valid key view",
  )
  assert_cond(
    ws_tf.next_valid_key_view() == Some(email_tf),
    "Fix 3: next_valid_key_view from Workspace name should be Email (skipping disabled API key and parked Scales inputs)",
  )
  assert_cond(
    win.make_first_responder(Some(ws_tf.as_nsresponder())),
    "Fix 3: make_first_responder(Workspace name) failed",
  )
  assert_cond(
    ws_tf.is_first_responder_or_field_editor() &&
    session.get_node(ws_sid).unwrap().focused,
    "Fix 3: Workspace name focus did not sync to HostNode",
  )
  win.select_key_view_following_view(ws_tf)
  assert_cond(
    email_tf.is_first_responder_or_field_editor() &&
    session.get_node(email_sid).unwrap().focused &&
    !session.get_node(ws_sid).unwrap().focused,
    "Fix 3: Tab (select_key_view_following_view) did not move focus to Email",
  )
  win.select_key_view_preceding_view(email_tf)
  assert_cond(
    ws_tf.is_first_responder_or_field_editor() &&
    session.get_node(ws_sid).unwrap().focused &&
    !session.get_node(email_sid).unwrap().focused,
    "Fix 3: Shift+Tab (select_key_view_preceding_view) did not return focus to Workspace name",
  )
  ignore(win.make_first_responder(None))

  // ── Fix 4 & 5: Zero idle/scroll SheetProbe work + 10 same-breakpoint resizes with 0 Tailwind restyles ──
  sheet_dirty.val = false
  ignore(surface.scroll_testid("workspace-scroll", 0.0, 420.0))
  assert_cond(
    !sheet_dirty.val,
    "Fix 4: scrolling workspace unexpectedly dirtied SheetProbe",
  )

  // Reset to exact 1478x945 before measuring 10 consecutive same-breakpoint resizes -> 1300x900
  win.set_content_size(@CoreFoundation.CGSize::new(1478.0, 945.0))
  root.flush()
  let live_nodes : Array[@UiHost.HostNode[Int32]] = []
  collect_live_nodes(session.root_node(), live_nodes)
  let init_inherited_vw : Array[Double?] = Array(capacity=live_nodes.length())
  for n in live_nodes {
    init_inherited_vw.push(
      n.last_node_inherited.map(fn(ctx) { ctx.viewport_w }),
    )
  }
  let t0 = now_ms()
  for step in 1..<=10 {
    let f = step.to_double() / 10.0
    let w = 1478.0 - 178.0 * f
    let h = 945.0 - 45.0 * f
    win.set_content_size(@CoreFoundation.CGSize::new(w, h))
  }
  let elapsed_ms = now_ms() - t0
  let mut restyled_nodes = 0
  for idx in 0..<live_nodes.length() {
    let cur_vw = live_nodes[idx].last_node_inherited.map(fn(ctx) {
      ctx.viewport_w
    })
    if cur_vw != init_inherited_vw[idx] {
      restyled_nodes += 1
    }
  }
  let ms_per_frame = elapsed_ms / 10.0
  println(
    "wave42 resize benchmark (10 steps 1478x945->1300x900, live_nodes=\{live_nodes.length()}): total=\{elapsed_ms}ms avg=\{ms_per_frame}ms/frame restyled_nodes=\{restyled_nodes}",
  )
  assert_cond(
    restyled_nodes == 0,
    "Fix 5: expected 0 Tailwind restyled nodes across 10 same-breakpoint resizes, got \{restyled_nodes}",
  )
  // Restore reference viewport size.
  win.set_content_size(@CoreFoundation.CGSize::new(1478.0, 945.0))
}

///|
fn parse_scroll_double(s : String) -> Double? {
  let trimmed = s.trim()
  if trimmed.is_empty() {
    return None
  }
  let mut val = 0.0
  let mut frac = 0.0
  let mut div = 1.0
  let mut seen_dot = false
  let mut digits = 0
  for ch in trimmed {
    if ch >= '0' && ch <= '9' {
      let d = (ch.to_int() - '0'.to_int()).to_double()
      if seen_dot {
        div = div * 10.0
        frac = frac + d / div
      } else {
        val = val * 10.0 + d
      }
      digits += 1
    } else if ch == '.' && !seen_dot {
      seen_dot = true
    } else {
      return None
    }
  }
  if digits == 0 {
    None
  } else {
    Some(val + frac)
  }
}

///|
fn parse_tab_arg(raw : String) -> @StudioApp.StudioTab {
  match raw {
    "gallery" => Gallery
    "showcase" => Showcase
    _ => Scales
  }
}

///|

///|
fn run_w3d_resize_probe(
  surface : @UiAppKit.AppKitSurface,
  root : @UiNativeReconciler.MountedNativeRoot[
    Int32,
    @StudioApp.StudioModel,
    @StudioApp.StudioMsg,
  ],
  tab_label : String,
  tab_testid : String,
) -> Unit {
  let win = surface.window()
  if !tab_testid.is_empty() {
    assert_cond(
      surface.click_testid(tab_testid),
      "w3d_bench_resize failed to click " + tab_testid,
    )
  }
  win.set_content_size(@CoreFoundation.CGSize::new(1478.0, 945.0))
  root.flush()
  let live_nodes : Array[@UiHost.HostNode[Int32]] = []
  collect_live_nodes(root.session().root_node(), live_nodes)
  let t0 = now_ms()
  for step in 1..<=10 {
    let f = step.to_double() / 10.0
    let w = 1478.0 - 178.0 * f
    let h = 945.0 - 45.0 * f
    win.set_content_size(@CoreFoundation.CGSize::new(w, h))
  }
  let elapsed_ms = now_ms() - t0
  let avg_ms = elapsed_ms / 10.0
  println(
    "w3d_bench_resize[\{tab_label}] (10 steps 1478x945->1300x900, live_nodes=\{live_nodes.length()}): total=\{elapsed_ms}ms avg=\{avg_ms}ms/frame",
  )
  win.set_content_size(@CoreFoundation.CGSize::new(1478.0, 945.0))
}

///|
fn schedule_automation(
  app : @AppKit.NSApplication,
  surface : @UiAppKit.AppKitSurface,
  root : @UiNativeReconciler.MountedNativeRoot[
    Int32,
    @StudioApp.StudioModel,
    @StudioApp.StudioMsg,
  ],
  smoke : Bool,
  bench_resize : Bool,
  screenshot_path : String?,
  scroll_y : Double?,
  sidebar_scroll_y : Double?,
  sheet_dirty : Ref[Bool],
  keep_timers : Array[@Foundation.NSTimer],
) -> Unit {
  let timer = @Foundation.NSTimer::scheduled_timer_with_time_interval_repeats(
    0.08,
    false,
    block=fn(_t) {
      if bench_resize {
        run_w3d_resize_probe(surface, root, "Scales", "")
        run_w3d_resize_probe(surface, root, "Gallery", "view-tab-gallery")
        println("design-studio w3d bench-resize: PASS")
        root.dispose()
        surface.close()
        app.stop_and_wake()
        return
      }
      if smoke {
        assert_cond(
          surface.node_by_testid("inspector-sidebar") is Some(_),
          "missing inspector-sidebar",
        )
        assert_cond(
          surface.node_by_testid("preview-workspace") is Some(_),
          "missing preview-workspace",
        )
        assert_cond(
          surface.node_by_testid("tab-content-scales") is Some(_),
          "missing tab-content-scales",
        )
        assert_cond(
          surface.click_testid("preset-joyful-tactile"),
          "failed to click preset-joyful-tactile",
        )
        assert_cond(
          root.model().active_preset_id == "joyful-tactile",
          "preset did not switch to joyful-tactile",
        )
        assert_cond(
          surface.click_testid("view-tab-gallery"),
          "failed to click view-tab-gallery",
        )
        assert_cond(
          root.model().active_tab == @StudioApp.StudioTab::Gallery &&
          surface.node_by_testid("tab-content-gallery") is Some(_),
          "failed to switch to gallery tab",
        )
        // "Open Spring Lab" really scrolls the workspace to the #spring-lab card.
        let lab_view = surface
          .view_of(surface.node_by_testid("gallery-spring-lab").unwrap())
          .unwrap()
        let lab_top = fn() {
          let r = lab_view.convert_rect_to_view(lab_view.bounds())
          r.origin.y + r.size.height
        }
        assert_cond(lab_top() < 0.0, "spring lab should start below the fold")
        assert_cond(
          surface.click_testid("gallery-open-spring-lab"),
          "failed to click gallery-open-spring-lab",
        )
        // Window coordinates (y up): the card top now sits just under the
        // top edge (scroll-margin 16).
        assert_cond(
          lab_top() > 600.0,
          "Open Spring Lab did not scroll the spring lab into view",
        )
        assert_cond(
          root.model().sheet_rules > 0,
          "live TailwindSheet stats were not published",
        )
        // Cartridge stacks its halftone texture over the whole gallery: real
        // window hit testing must fall through it (pointer-events-none) to
        // the controls underneath.
        assert_cond(
          surface.node_by_testid("gallery-texture") is Some(_),
          "missing gallery-texture overlay",
        )
        assert_cond(
          surface.click_through_window_testid("gallery-primary-btn"),
          "gallery-texture intercepted the click on gallery-primary-btn",
        )
        assert_cond(
          surface.node_by_testid("studio-toast") is Some(_),
          "studio-toast did not appear after gallery-primary-btn click",
        )
        assert_cond(
          surface.click_through_window_testid("gallery-switch"),
          "gallery-texture intercepted the click on gallery-switch",
        )
        assert_cond(
          !root.model().gallery_switch_autosave,
          "gallery-switch did not toggle",
        )
        assert_cond(
          surface.click_through_window_testid("gallery-checkbox"),
          "gallery-texture intercepted the click on gallery-checkbox",
        )
        assert_cond(
          !root.model().gallery_checked_wcag,
          "gallery-checkbox did not toggle",
        )
        run_wave42_smoke_checks(surface, root, sheet_dirty)
        // Tokyo 90s: scanlines over the gallery and the showcase.
        assert_cond(
          surface.click_testid("preset-vaporwave-pixel"),
          "failed to click preset-vaporwave-pixel",
        )
        assert_cond(
          root.model().active_preset_id == "vaporwave-pixel",
          "preset did not switch to vaporwave-pixel",
        )
        assert_cond(
          surface.click_through_window_testid("gallery-checkbox"),
          "scanlines intercepted the click on gallery-checkbox",
        )
        assert_cond(
          root.model().gallery_checked_wcag,
          "gallery-checkbox did not toggle back under scanlines",
        )
        assert_cond(
          surface.click_through_window_testid("gallery-primary-btn"),
          "scanlines intercepted the click on gallery-primary-btn",
        )
        assert_cond(
          surface.node_by_testid("studio-toast") is Some(_),
          "studio-toast missing after the Tokyo gallery-primary-btn click",
        )
        assert_cond(
          surface.click_testid("view-tab-showcase"),
          "failed to click view-tab-showcase",
        )
        assert_cond(
          root.model().active_tab == @StudioApp.StudioTab::Showcase &&
          surface.node_by_testid("tab-content-showcase") is Some(_),
          "failed to switch to showcase tab",
        )
        assert_cond(
          surface.node_by_testid("showcase-texture") is Some(_),
          "missing showcase-texture overlay",
        )
        let active_before = root.model().showcase_window_active
        assert_cond(
          surface.click_through_window_testid("showcase-window-active-switch"),
          "scanlines intercepted the click on showcase-window-active-switch",
        )
        assert_cond(
          root.model().showcase_window_active != active_before,
          "showcase-window-active-switch did not toggle",
        )
        assert_cond(
          surface.click_through_window_testid("showcase-screen-dashboard"),
          "scanlines intercepted the click on showcase-screen-dashboard",
        )
        assert_cond(
          root.model().showcase_screen == "dashboard",
          "showcase-screen did not switch to dashboard",
        )
        assert_cond(
          surface.click_testid("view-tab-scales"),
          "failed to click view-tab-scales",
        )
        assert_cond(
          root.model().active_tab == @StudioApp.StudioTab::Scales,
          "failed to switch back to scales tab",
        )
        assert_cond(
          surface.click_testid("header-export-mbt"),
          "failed to click header-export-mbt",
        )
        assert_cond(
          surface.node_by_testid("studio-toast") is Some(_),
          "studio-toast missing after header-export-mbt",
        )
        assert_cond(
          surface.click_testid("header-export-btn"),
          "failed to click header-export-btn",
        )
        assert_cond(
          root.model().active_tab == @StudioApp.StudioTab::Scales &&
          surface.node_by_testid("studio-toast") is Some(_),
          "header-export-btn did not activate scales + toast",
        )
        println("design-studio macos smoke: PASS")
      }
      match screenshot_path {
        Some(png_path) => {
          root.relayout()
          match sidebar_scroll_y {
            Some(sy) =>
              ignore(surface.scroll_testid("inspector-sidebar", 0.0, sy))
            None => ()
          }
          match scroll_y {
            Some(sy) =>
              ignore(surface.scroll_testid("workspace-scroll", 0.0, sy))
            None => ()
          }
          assert_cond(
            surface.capture_window_composited_png(png_path) ||
            surface.capture_window_png(png_path),
            "capture_window_png failed for " + png_path,
          )
          println("captured screenshot: " + png_path)
        }
        None => ()
      }
      root.dispose()
      surface.close()
      app.stop_and_wake()
    },
  )
  keep_timers.push(timer)
}

///|
fn parse_ws_port_arg(raw : String) -> Int32? {
  if raw.length() == 0 {
    return None
  }
  let mut acc = 0
  for i = 0; i < raw.length(); i = i + 1 {
    let cu = raw[i].to_int()
    if cu < 48 || cu > 57 {
      return None
    }
    acc = acc * 10 + (cu - 48)
    if acc > 65535 {
      return Some(65535)
    }
  }
  Some(acc)
}

///|
fn main {
  // Web parity: CSS `-webkit-font-smoothing: antialiased` (must precede NSApp init).
  @UiAppKit.set_text_font_smoothing(false)
  let args = @env.args()
  let mut smoke = false
  let mut bench_resize = false
  let mut preset_id = "material-tonal"
  let mut tab : @StudioApp.StudioTab = Scales
  let mut showcase_screen = "agent"
  let mut screenshot_path : String? = None
  let mut scroll_y : Double? = None
  let mut sidebar_scroll_y : Double? = None
  let mut devtools_ws_port : Int32? = None
  let mut devtools_ws_host = "0.0.0.0"
  let mut i = 1
  while i < args.length() {
    match args[i] {
      "--smoke" | "--smoke-test" => smoke = true
      "--bench-resize" => bench_resize = true
      "--preset" =>
        if i + 1 < args.length() {
          i += 1
          preset_id = args[i]
        }
      "--tab" =>
        if i + 1 < args.length() {
          i += 1
          tab = parse_tab_arg(args[i])
        }
      "--showcase" =>
        if i + 1 < args.length() {
          i += 1
          showcase_screen = args[i]
        }
      "--screenshot" =>
        if i + 1 < args.length() {
          i += 1
          screenshot_path = Some(args[i])
        }
      "--scroll-y" =>
        if i + 1 < args.length() {
          i += 1
          scroll_y = parse_scroll_double(args[i])
        }
      "--sidebar-scroll-y" =>
        if i + 1 < args.length() {
          i += 1
          sidebar_scroll_y = parse_scroll_double(args[i])
        }
      "--devtools-ws" =>
        if i + 1 < args.length() {
          i += 1
          devtools_ws_port = parse_ws_port_arg(args[i])
        }
      "--devtools-ws-host" =>
        if i + 1 < args.length() {
          i += 1
          devtools_ws_host = args[i]
        }
      _ => ()
    }
    i += 1
  }

  let app = @AppKit.ns_app()
  ignore(
    app.set_activation_policy(@AppKit.NSApplicationActivationPolicy::regular()),
  )
  let window = @UiAppKit.make_vibrant_window(
    title="Color System Studio v3 — UiNative + UiKit",
    // ColorStudio is reviewed in a 1478 x 945 viewport: the same
    // content width keeps wrapping rows (Buttons & Badges) identical.
    width=1478.0,
    height=945.0,
    min_width=1024.0,
    min_height=640.0,
    chromeless=true,
    // Captures and smoke run at the reference size even on a smaller display.
    fit_screen=!smoke && !bench_resize && screenshot_path is None,
  )
  if smoke || bench_resize || screenshot_path is Some(_) {
    // AppKit clamps a window to the screen it is shown on: capture on the
    // widest display so the reference width survives a portrait main screen.
    let mut widest : @AppKit.NSScreen? = None
    for sc in @AppKit.NSScreen::all_screens() {
      if widest is Some(w) && w.frame().size.width >= sc.frame().size.width {
        continue
      }
      widest = Some(sc)
    }
    if widest is Some(sc) {
      let vf = sc.visible_frame()
      let sz = window.frame().size
      window.set_frame_origin(
        @CoreFoundation.CGPoint::new(
          vf.origin.x + ((vf.size.width - sz.width) / 2.0).max(0.0),
          vf.origin.y + ((vf.size.height - sz.height) / 2.0).max(0.0),
        ),
      )
    }
  }
  let hub = @UiNative.DeviceHub::new()
  let design_hub = @UiNative.DesignHub::new()
  @StudioApp.set_studio_clock(now_ms)
  let (surface, root) = @UiAppKit.mount_window(
    window,
    @StudioApp.studio_app_with(
      hub,
      design_hub~,
      preset_id~,
      tab~,
      showcase_screen~,
    ),
    (),
    device_hub=hub,
    design_hub~,
    setup_session=fn(surf, sess) { @UiAppKit.register_canvas_view(surf, sess) },
  )
  let canvas_cache = @StudioApp.CanvasSyncCache::new()
  @StudioApp.sync_studio_canvases(root.session(), root.model(), canvas_cache)
  let sheet_dirty = Ref(true)
  let publishing_sheet_stats = Ref(false)
  let live_ws : Ref[LiveDesignStudioDevtools?] = Ref(None)
  match devtools_ws_port {
    Some(port) =>
      match
        LiveDesignStudioDevtools::start(
          surface,
          root,
          port,
          host=devtools_ws_host,
          on_env=fn(env) {
            if env.color_scheme == "dark" {
              root.send(@StudioApp.SetPreviewDark(true))
              sheet_dirty.val = true
            } else if env.color_scheme == "light" {
              root.send(@StudioApp.SetPreviewDark(false))
              sheet_dirty.val = true
            }
          },
        ) {
        Ok(ws) => {
          println(
            "DESIGN_STUDIO_DEVTOOLS_WS: \{devtools_ws_host}:\{ws.bound_port()}",
          )
          live_ws.val = Some(ws)
        }
        Err(e) => abort("DESIGN STUDIO --devtools-ws FAILED: " + e)
      }
    None => ()
  }
  let canvas_unsub = root
    .session()
    .add_after_flush_hook(fn() {
      if !publishing_sheet_stats.val {
        sheet_dirty.val = true
      }
      @StudioApp.sync_studio_canvases(
        root.session(),
        root.model(),
        canvas_cache,
      )
      match live_ws.val {
        Some(ws) => ws.on_flush()
        None => ()
      }
    })
  let menu_subs = @UiAppKit.setup_standard_menus(
    app,
    app_name="Color System Studio",
  )

  let app_del = @AppKit.app_delegate(
    should_terminate_after_last_window_closed=fn(_) { true },
    on_will_terminate=fn(_) {
      match live_ws.val {
        Some(ws) => {
          ws.close()
          live_ws.val = None
        }
        None => ()
      }
      root.dispose()
      surface.close()
    },
  )
  match app_del {
    Some(del) =>
      app.set_delegate(
        Some(@AppKit.NSApplicationDelegate::from_object(del.as_object())),
      )
    None => ()
  }

  window.make_key_and_order_front()
  if !smoke && !bench_resize && screenshot_path is None {
    app.activate()
  }

  let timers : Array[@Foundation.NSTimer] = []
  // Live "TailwindSheet: N rules · X KB": compile the class lists that are
  // actually mounted, now and whenever they (or the theme) change.
  let sheet_probe = SheetProbe::new()
  sheet_dirty.val = false
  sheet_probe.publish(root, publishing_sheet_stats)
  timers.push(
    @Foundation.NSTimer::scheduled_timer_with_time_interval_repeats(
      0.75,
      true,
      block=fn(_t) {
        if !sheet_dirty.val {
          return
        }
        sheet_dirty.val = false
        sheet_probe.publish(root, publishing_sheet_stats)
      },
    ),
  )
  if live_ws.val is Some(_) {
    timers.push(
      @Foundation.NSTimer::scheduled_timer_with_time_interval_repeats(
        0.02,
        true,
        block=fn(_t) {
          match live_ws.val {
            Some(ws) => ws.poll()
            None => ()
          }
        },
      ),
    )
  }
  if smoke || bench_resize || screenshot_path is Some(_) {
    schedule_automation(
      app, surface, root, smoke, bench_resize, screenshot_path, scroll_y, sidebar_scroll_y,
      sheet_dirty, timers,
    )
  }

  app.run()
  ignore(app_del)
  ignore(menu_subs)
  ignore(timers)
  ignore(canvas_unsub)
}

///|
fn now_ms() -> Double {
  @QuartzCore.ca_current_media_time() * 1000.0
}

///|
/// Native counterpart of the Web dogfood pass: every class list of the mounted
/// tree goes through a real TailwindSheet; the rule count, CSS size and compile
/// time feed the sidebar pill and the KPI card.
priv struct SheetProbe {
  mut lists : Int32
  mut chars : Int32
  mut snapshot : @StudioCore.StudioSnapshot?
  mut last_published_rules : Int32
  mut last_published_bytes : Int32
}

///|
fn SheetProbe::new() -> SheetProbe {
  {
    lists: -1,
    chars: -1,
    snapshot: None,
    last_published_rules: -1,
    last_published_bytes: -1,
  }
}

///|
fn SheetProbe::publish(
  self : SheetProbe,
  root : @UiNativeReconciler.MountedNativeRoot[
    Int32,
    @StudioApp.StudioModel,
    @StudioApp.StudioMsg,
  ],
  publishing_guard : Ref[Bool],
) -> Unit {
  let model = root.model()
  let lists = root.class_lists()
  let mut chars = 0
  for c in lists {
    chars += c.length()
  }
  let same_theme = match self.snapshot {
    Some(prev) => physical_equal(prev, model.snapshot)
    None => false
  }
  if same_theme && lists.length() == self.lists && chars == self.chars {
    return
  }
  self.lists = lists.length()
  self.chars = chars
  self.snapshot = Some(model.snapshot)
  let t0 = now_ms()
  let sheet = @Tailwind.TailwindSheet::new(design=model.snapshot.design)
  for c in lists {
    sheet.add_classes(c)
  }
  let css = sheet.to_css()
  let ms = now_ms() - t0
  let rules = sheet.rule_count()
  let bytes = css.length()
  if self.last_published_rules > 0 &&
    rules == self.last_published_rules &&
    bytes == self.last_published_bytes {
    return
  }
  self.last_published_rules = rules
  self.last_published_bytes = bytes
  publishing_guard.val = true
  root.send(@StudioApp.SetSheetStats(rules, bytes, ms))
  publishing_guard.val = false
}
