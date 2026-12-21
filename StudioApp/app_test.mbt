///|
test "StudioApp mounts, switches presets/tabs/scales/gallery/showcase, saves/pins/simulates CVD, and isolates theme_scope" {
  let hub = @UiNative.DeviceHub::new()
  let design_hub = @UiNative.DesignHub::new()
  let comp = @StudioApp.studio_app(hub, design_hub~)
  let host = @UiNativeTesting.MockNativeHost::new()
  let root = @UiNativeReconciler.mount_root(
    host.host_ops(),
    comp,
    (),
    device=hub,
    design_hub~,
    setup_session=fn(sess) { @UiNativeTesting.register_canvas_view(host, sess) },
  )

  // Default preset is Material 3 ("material-tonal")
  assert_eq(root.model().active_preset_id, "material-tonal")
  assert_true(design_hub.scoped_design_system("preview") is Some(_))
  assert_true(host.node_by_testid("inspector-sidebar") is Some(_))
  assert_true(host.node_by_testid("preview-workspace") is Some(_))
  assert_true(host.node_by_testid("tab-content-scales") is Some(_))

  let sidebar_id = host.node_by_testid("inspector-sidebar").unwrap()
  let preview_id = host.node_by_testid("preview-workspace").unwrap()
  let sidebar_vis_before = host.visuals_of(sidebar_id).unwrap()
  let preview_vis_before = host.visuals_of(preview_id).unwrap()

  // Switch preset to Tokyo 90s ("vaporwave-pixel", prefers dark!): like the Web
  // page, the rail and shell take the theme's colours ("chrome" scope, stock
  // shape) while the preview regions take the full DesignSystemSpec.
  let tokyo_btn = host.node_by_testid("preset-vaporwave-pixel").unwrap()
  host.click(tokyo_btn)
  assert_eq(root.model().active_preset_id, "vaporwave-pixel")
  assert_true(root.model().config.is_dark)
  let sidebar_vis_after = host.visuals_of(sidebar_id).unwrap()
  let preview_vis_after = host.visuals_of(preview_id).unwrap()
  assert_true(design_hub.scoped_design_system("chrome") is Some(_))
  assert_true(
    sidebar_vis_before.view.background != sidebar_vis_after.view.background,
  )
  assert_true(
    preview_vis_before.view.background != preview_vis_after.view.background,
  )

  // Scales interactions: Swatch Inspector, Matrix mode, Token Filter, and Section 7 Copy exports
  let sw_btn = host.node_by_testid("swatch-Accent-500").unwrap()
  host.click(sw_btn)
  assert_true(host.node_by_testid("swatch-inspector") is Some(_))
  root.send(SetMatrixMode("apca"))
  let mat_cell = host.node_by_testid("matrix-7-0").unwrap()
  host.click(mat_cell)
  assert_eq(root.model().selected_matrix_cell, (7, 0))
  let tok_filter = host.node_by_testid("token-filter-input").unwrap()
  host.edit_text(tok_filter, "primary")
  assert_eq(root.model().token_filter, "primary")

  let copy_btn = host.node_by_testid("copy-mbt-btn").unwrap()
  host.click(copy_btn)
  assert_true(host.clipboard_text().contains("studio_design_system"))
  assert_true(host.node_by_testid("studio-toast") is Some(_))

  // Switch export format tabs including previously static ones
  let shadcn_tab = host.node_by_testid("export-tab-shadcn-css").unwrap()
  host.click(shadcn_tab)
  assert_eq(root.model().export_format, "shadcn-css")
  let mbt_tab = host.node_by_testid("export-tab-mbt").unwrap()
  host.click(mbt_tab)
  assert_eq(root.model().export_format, "mbt")

  // Switch tab to Components Gallery via top tab button and interact with controls + invoice rows
  let gallery_tab = host.node_by_testid("view-tab-gallery").unwrap()
  host.click(gallery_tab)
  assert_eq(root.model().active_tab, Gallery)
  assert_true(host.node_by_testid("tab-content-gallery") is Some(_))

  let g_input = host.node_by_testid("gallery-input").unwrap()
  host.edit_text(g_input, "custom-kit")
  assert_eq(root.model().gallery_input, "custom-kit")

  let g_slider = host.node_by_testid("gallery-slider").unwrap()
  host.change_num(g_slider, 88.0)
  assert_true((root.model().gallery_slider - 88.0).abs() < 1.0e-6)

  let g_switch = host.node_by_testid("gallery-switch").unwrap()
  host.click(g_switch)
  assert_false(root.model().gallery_switch_autosave)

  let g_checkbox = host.node_by_testid("gallery-checkbox").unwrap()
  host.click(g_checkbox)
  assert_false(root.model().gallery_checked_wcag)

  root.send(GalleryToggleRegion)
  assert_true(root.model().gallery_region_open)
  root.send(GallerySetRegion("eu-central"))
  assert_eq(root.model().gallery_region, "eu-central")
  assert_false(root.model().gallery_region_open)

  let dlg_btn = host.node_by_testid("gallery-open-dialog-btn").unwrap()
  host.click(dlg_btn)
  assert_true(root.model().gallery_dialog_open)
  assert_true(host.node_by_testid("gallery-dialog") is Some(_))
  root.send(GallerySetDialogOpen(false))
  assert_false(root.model().gallery_dialog_open)

  let inv_row = host.node_by_testid("invoice-row-INV-2042").unwrap()
  host.click(inv_row)
  assert_eq(root.model().gallery_selected_invoices.get("INV-2042"), Some(true))

  // Switch tab to App Showcase via top tab button, toggle dashboard & composer & window focus
  let showcase_tab = host.node_by_testid("view-tab-showcase").unwrap()
  host.click(showcase_tab)
  assert_eq(root.model().active_tab, Showcase)
  assert_true(host.node_by_testid("tab-content-showcase") is Some(_))
  let composer = host.node_by_testid("showcase-composer-input").unwrap()
  host.edit_text(composer, "Verify OKLCH spread")
  let send_btn = host.node_by_testid("showcase-send-btn").unwrap()
  host.click(send_btn)
  assert_eq(root.model().showcase_sent_messages.length(), 1)
  let win_sw = host.node_by_testid("showcase-window-active-switch").unwrap()
  host.click(win_sw)
  assert_false(root.model().showcase_window_active)
  root.send(ShowcaseSetScreen("dashboard"))
  assert_eq(root.model().showcase_screen, "dashboard")

  // Sidebar: Save theme, pin/unpin HOLT palette slot, toggle CVD, edit seeds
  let save_btn = host.node_by_testid("sidebar-save-btn").unwrap()
  host.click(save_btn)
  assert_eq(root.model().saved_themes.length(), 1)
  assert_false(root.model().dirty)

  root.send(ToggleSection("palette"))
  let acc_pin = host.node_by_testid("palette-slot-accent").unwrap()
  host.edit_text(acc_pin, "#123456")
  assert_eq(root.model().config.pinned_slots.get("accent"), Some("#123456"))
  let unpin_btn = host.node_by_testid("unpin-all-slots-btn").unwrap()
  host.click(unpin_btn)
  assert_eq(root.model().config.pinned_slots.length(), 0)

  root.send(SetCvdMode("protanopia"))
  assert_eq(root.model().config.cvd_mode, "protanopia")

  // Header Export & Share jumps back to Scales and reveals toast
  let hdr_export = host.node_by_testid("header-export-btn").unwrap()
  host.click(hdr_export)
  assert_eq(root.model().active_tab, Scales)
  assert_true(host.node_by_testid("studio-toast") is Some(_))

  // Seeds is open by default (matching Web index.html); verify seed-accent is immediately reachable
  let seed_accent = host.node_by_testid("seed-accent").unwrap()
  host.edit_text(seed_accent, "#ff3366")
  assert_eq(root.model().config.accent.to_hex().to_lower(), "#ff3366")
  // ToggleSection closes and re-opens seeds cleanly
  root.send(ToggleSection("seeds"))
  assert_true(host.node_by_testid("seed-accent") is None)
  root.send(ToggleSection("seeds"))
  assert_true(host.node_by_testid("seed-accent") is Some(_))

  let contrast_slider = host.node_by_testid("surface-contrast-slider").unwrap()
  host.change_num(contrast_slider, 80.0)
  assert_true((root.model().config.contrast - 80.0).abs() < 1.0e-6)

  root.dispose()
}

///|
test "Motion sliders edit the selected spring; saved themes rename inline; live stats and viewport reach the view" {
  let hub = @UiNative.DeviceHub::new()
  let design_hub = @UiNative.DesignHub::new()
  let clock : Ref[Double] = Ref(0.0)
  @StudioApp.set_studio_clock(fn() {
    clock.val += 2.5
    clock.val
  })
  let comp = @StudioApp.studio_app(hub, design_hub~)
  let host = @UiNativeTesting.MockNativeHost::new()
  let root = @UiNativeReconciler.mount_root(
    host.host_ops(),
    comp,
    (),
    device=hub,
    design_hub~,
    setup_session=fn(sess) { @UiNativeTesting.register_canvas_view(host, sess) },
  )
  // compute_snapshot is timed with the host clock.
  assert_eq(root.model().compute_ms, 2.5)

  // Springs: chips select, sliders tune only that spring.
  let snappy0 = root.model().config.springs.get("snappy").unwrap()
  let bouncy0 = root.model().config.springs.get("bouncy").unwrap()
  root.send(SetSpringPreset("bouncy"))
  assert_eq(root.model().active_spring, "bouncy")
  assert_eq(root.model().config.springs.get("bouncy").unwrap(), bouncy0)
  root.send(SetSpringParam(0, 500.0))
  root.send(SetSpringParam(1, 12.5))
  root.send(SetSpringParam(2, 1.5))
  assert_eq(
    root.model().config.springs.get("bouncy").unwrap(),
    (500.0, 12.5, 1.5),
  )
  assert_eq(root.model().config.springs.get("snappy").unwrap(), snappy0)
  assert_true(root.model().dirty)

  // Saved themes: ✎ opens an inline editor, ✓ commits, ↺ cancels.
  root.send(SaveTheme)
  let id = root.model().saved_themes[0].id
  let old_name = root.model().saved_themes[0].name
  host.click(host.node_by_testid("rename-saved-\{id}").unwrap())
  assert_eq(root.model().renaming, Some((id, old_name)))
  let input = host.node_by_testid("rename-input-\{id}").unwrap()
  host.edit_text(input, "  Night Shift  ")
  host.click(host.node_by_testid("rename-ok-\{id}").unwrap())
  assert_eq(root.model().renaming, None)
  assert_eq(root.model().saved_themes[0].name, "Night Shift")
  assert_eq(root.model().saved_themes[0].config.name, "Night Shift")
  // It was the active, clean theme: the working copy follows the rename.
  assert_eq(root.model().config.name, "Night Shift")
  host.click(host.node_by_testid("rename-saved-\{id}").unwrap())
  root.send(EditRename("discarded"))
  host.click(host.node_by_testid("rename-cancel-\{id}").unwrap())
  assert_eq(root.model().saved_themes[0].name, "Night Shift")

  // Live sheet stats replace the placeholder pill.
  root.send(SetSheetStats(918, 44340, 4.2))
  assert_eq(root.model().sheet_rules, 918)

  // Window width drives the chart scale (snapped to 4pt).
  hub.set_dimensions({ width: 1601.0, height: 900.0, scale: 2.0, })
  assert_eq(root.model().viewport_w, 1600.0)
  @StudioApp.set_studio_clock(fn() { 0.0 })
  root.dispose()
}

///|
test "Signature Style pointer feedback: lift / press offsets and press scale reach button visuals" {
  let probe = fn(preset_id : String) {
    let hub = @UiNative.DeviceHub::new()
    let design_hub = @UiNative.DesignHub::new()
    let comp = @StudioApp.studio_app_with(
      hub,
      design_hub~,
      preset_id~,
      tab=Gallery,
    )
    let host = @UiNativeTesting.MockNativeHost::new()
    let root = @UiNativeReconciler.mount_root(
      host.host_ops(),
      comp,
      (),
      device=hub,
      design_hub~,
      setup_session=fn(sess) {
        @UiNativeTesting.register_canvas_view(host, sess)
      },
    )
    let btn = host.node_by_testid("gallery-primary-btn").unwrap()
    let idle = host.visuals_of(btn).unwrap().view.transform
    host.hover(btn, true)
    let hover = host.visuals_of(btn).unwrap().view.transform
    host.press_in(btn)
    let active = host.visuals_of(btn).unwrap().view.transform
    let design = root.model().snapshot.design
    root.dispose()
    (idle, hover, active, design)
  }
  // Tokyo 90s (pixel): hover lifts up-left 2px, press travels the edge depth.
  let (idle, hover, active, design) = probe("vaporwave-pixel")
  assert_true(idle.is_identity())
  assert_eq((hover.tx, hover.ty), (-2.0, -2.0))
  let depth = design.tokens.numbers.get("press-y").unwrap()
  assert_true(depth > 0.0)
  assert_eq((active.tx, active.ty, active.sx), (depth, depth, 1.0))
  assert_eq(design.resolve_var("--label-case"), Some("uppercase"))
  assert_eq(design.resolve_var("--surface-backdrop"), Some("none"))
  // Cartridge (tactile): lift -2px, press down by the edge depth.
  let (_, hover, active, _) = probe("joyful-tactile")
  assert_eq((hover.tx, hover.ty), (0.0, -2.0))
  assert_true(active.ty > 0.0 && active.tx == 0.0)
  // Apple HIG (glass): answers in place with a press scale.
  let (_, hover, active, design) = probe("cupertino-glass")
  assert_true(hover.is_identity())
  assert_eq((active.sx, active.sy), (0.97, 0.97))
  assert_eq(
    design.resolve_var("--surface-backdrop"),
    Some("blur(28px) saturate(180%)"),
  )
  // WinUI 3 (mica): state layers only.
  let (_, hover, active, design) = probe("fluent-mica")
  assert_true(hover.is_identity() && active.is_identity())
  assert_eq(
    design.resolve_var("--surface-backdrop"),
    Some("blur(30px) saturate(125%)"),
  )
  assert_eq(design.resolve_var("--label-weight"), Some("400"))
}

///|
test "Ambient canvas, texture overlay and the solver's white-kept tag reach the preview" {
  let probe = fn(
    preset_id : String,
    tab : @StudioApp.StudioTab,
    scope : String,
  ) {
    let hub = @UiNative.DeviceHub::new()
    let design_hub = @UiNative.DesignHub::new()
    let comp = @StudioApp.studio_app_with(hub, design_hub~, preset_id~, tab~)
    let host = @UiNativeTesting.MockNativeHost::new()
    let root = @UiNativeReconciler.mount_root(
      host.host_ops(),
      comp,
      (),
      device=hub,
      design_hub~,
      setup_session=fn(sess) {
        @UiNativeTesting.register_canvas_view(host, sess)
      },
    )
    let canvas = host
      .visuals_of(host.node_by_testid("\{scope}-canvas").unwrap())
      .unwrap()
    let texture = host
      .visuals_of(host.node_by_testid("\{scope}-texture").unwrap())
      .unwrap()
    let fills = root.model().snapshot.fills
    root.dispose()
    (canvas, texture, fills)
  }
  // Apple HIG: a multi-layer ambient canvas pinned to the viewport; no texture.
  let (canvas, texture, fills) = probe("cupertino-glass", Gallery, "gallery")
  let paint = canvas.view.background_paint.unwrap()
  assert_true(paint.layers.length() >= 2)
  assert_true(paint.fixed)
  assert_true(canvas.view.pointer_events is Some(None_))
  assert_true(texture.view.pointer_events is Some(None_))
  assert_true(texture.view.background_paint is None)
  // White on the HIG accent / danger seeds is kept although a WCAG 2.1 ratio
  // race would have flipped to black.
  for name in ["Accent", "Danger"] {
    let f = fills.iter().find_first(fn(f) { f.name == name }).unwrap()
    assert_true(!f.adjusted && f.wcag21_picks_black)
    assert_eq(f.on_hex.to_upper(), "#FFFFFF")
  }
  // Cartridge halftone and Tokyo scanlines are repeating tiles with a blend.
  let (_, texture, _) = probe("joyful-tactile", Gallery, "gallery")
  let halftone = texture.view.background_paint.unwrap()
  assert_true(halftone.size is Some(_))
  let (_, texture, _) = probe("vaporwave-pixel", Showcase, "showcase")
  let scan = texture.view.background_paint.unwrap()
  assert_true(scan.layers.length() >= 1)
  assert_true(texture.view.opacity < 1.0)
}

///|
fn count_nonzero_rgba_pixels(bs : Bytes) -> Int32 {
  let n = bs.length() / 4
  let mut painted = 0
  for i in 0..<n {
    let off = i * 4
    if bs[off + 3] != b'\x00' {
      painted += 1
    }
  }
  painted
}

///|
fn non_intentional_layout_issues(
  report : @UiHost.LayoutAuditReport,
) -> Array[@UiHost.LayoutAuditIssue] {
  let out : Array[@UiHost.LayoutAuditIssue] = []
  for issue in report.issues {
    let tid = issue.testid
    let is_ambient_bleed = (
        tid == "gallery-canvas" ||
        tid == "gallery-texture" ||
        tid == "showcase-canvas" ||
        tid == "showcase-texture"
      ) &&
      issue.kind == OutOfBoundsChild
    if !is_ambient_bleed {
      out.push(issue)
    }
  }
  out
}

///|
test "UiCanvas HDB1 vector charts render non-zero RGBA pixels across Scales, Gallery, and Sidebar Motion" {
  let hub = @UiNative.DeviceHub::new()
  let design_hub = @UiNative.DesignHub::new()
  hub.set_dimensions({ width: 1280.0, height: 820.0, scale: 2.0, })
  let comp = @StudioApp.studio_app(hub, design_hub~)
  let host = @UiNativeTesting.MockNativeHost::new(
    viewport_w=1280.0,
    viewport_h=820.0,
    scale=2.0,
  )
  let cache = @StudioApp.CanvasSyncCache::new()
  let root = @UiNativeReconciler.mount_root_host(
    host.host_ops(),
    comp,
    (),
    device=hub,
    design_hub~,
    setup_session=fn(sess) { @UiNativeTesting.register_canvas_view(host, sess) },
  )
  let sess = root.session()
  @StudioApp.sync_studio_canvases(sess, root.model(), cache)
  ignore(
    sess.add_after_flush_hook(fn() {
      @StudioApp.sync_studio_canvases(sess, root.model(), cache)
    }),
  )

  let check_canvas_paints = fn(testid : String) raise {
    let nid = host.node_by_testid(testid).unwrap()
    let rgba = match sess.run_op("readback_rgba", target_id=nid) {
      Ok(Bytes(bs)) => bs
      _ => abort("expected readback_rgba Bytes for \{testid}")
    }
    let painted = count_nonzero_rgba_pixels(rgba)
    assert_true(painted > 0)
    rgba
  }

  // Scales Section 1: Naive HSL & OKLCH vector ramp charts
  let hsl_before = check_canvas_paints(@StudioApp.RAMP_CHART_HSL_TESTID)
  let oklch_before = check_canvas_paints(@StudioApp.RAMP_CHART_OKLCH_TESTID)
  assert_true(hsl_before != oklch_before)

  // Toggling a chart hue repaints the ramp canvases
  root.send(ToggleChartHue("Accent"))
  let oklch_after = check_canvas_paints(@StudioApp.RAMP_CHART_OKLCH_TESTID)
  assert_true(oklch_after != oklch_before)

  // Sidebar Motion accordion mounts and paints sidebar-spring-canvas
  root.send(ToggleSection("motion"))
  let sb_before = check_canvas_paints(@StudioApp.SIDEBAR_SPRING_CANVAS_TESTID)
  root.send(SetSpringParam(0, 520.0))
  let sb_after = check_canvas_paints(@StudioApp.SIDEBAR_SPRING_CANVAS_TESTID)
  assert_true(sb_after != sb_before)

  // Gallery mounts and paints both spring step-response and sparkline canvases
  root.send(SetTab(Gallery))
  let _ = check_canvas_paints(@StudioApp.GALLERY_SPRING_CANVAS_TESTID)
  let _ = check_canvas_paints(@StudioApp.GALLERY_SPARK_CANVAS_TESTID)

  root.dispose()
}

///|
test "audit_layout_tree reports zero real overflows across Scales, Gallery, and Showcase" {
  let hub = @UiNative.DeviceHub::new()
  let design_hub = @UiNative.DesignHub::new()
  hub.set_dimensions({ width: 1280.0, height: 820.0, scale: 2.0, })
  let comp = @StudioApp.studio_app(hub, design_hub~)
  let host = @UiNativeTesting.MockNativeHost::new(
    viewport_w=1280.0,
    viewport_h=820.0,
    scale=2.0,
  )
  let root = @UiNativeReconciler.mount_root_host(
    host.host_ops(),
    comp,
    (),
    device=hub,
    design_hub~,
    setup_session=fn(sess) { @UiNativeTesting.register_canvas_view(host, sess) },
  )
  let sess = root.session()

  // Scales default + swatch inspector open
  assert_eq(non_intentional_layout_issues(sess.audit_layout_tree()).length(), 0)
  @UiNativeTesting.assert_layout_cache_parity(sess)
  host.click(host.node_by_testid("swatch-Accent-500").unwrap())
  assert_eq(non_intentional_layout_issues(sess.audit_layout_tree()).length(), 0)
  @UiNativeTesting.assert_layout_cache_parity(sess)
  root.send(ClearSwatchInspector)

  // Gallery
  root.send(SetTab(Gallery))
  let gal_issues = non_intentional_layout_issues(sess.audit_layout_tree())
  if !gal_issues.is_empty() {
    fail(
      "Gallery layout issues at 1280x820: \{gal_issues[0].kind} tid='\{gal_issues[0].testid}' detail='\{gal_issues[0].detail}'",
    )
  }
  @UiNativeTesting.assert_layout_cache_parity(sess)

  // Showcase Agent & Dashboard
  root.send(SetTab(Showcase))
  let agent_issues = non_intentional_layout_issues(sess.audit_layout_tree())
  if !agent_issues.is_empty() {
    let mut msg = "Showcase Agent layout issues at 1280x820:"
    for iss in agent_issues {
      msg = msg + " [\{iss.kind} tid='\{iss.testid}' detail='\{iss.detail}']"
    }
    fail(msg)
  }
  @UiNativeTesting.assert_layout_cache_parity(sess)
  root.send(ShowcaseSetScreen("dashboard"))
  let dash_issues = non_intentional_layout_issues(sess.audit_layout_tree())
  if !dash_issues.is_empty() {
    let mut msg = "Showcase Dashboard layout issues at 1280x820:"
    for iss in dash_issues {
      msg = msg + " [\{iss.kind} tid='\{iss.testid}' detail='\{iss.detail}']"
    }
    fail(msg)
  }
  @UiNativeTesting.assert_layout_cache_parity(sess)

  // Incremental relayout after viewport resize stays bit-exact with fresh Taffy solve
  hub.set_dimensions({ width: 1024.0, height: 768.0, scale: 2.0, })
  @UiNativeTesting.assert_layout_cache_parity(sess)

  root.dispose()
}

///|
test "Keyed swatch click and memoized toggles avoid full subtree rebuilds while staying reactive" {
  let hub = @UiNative.DeviceHub::new()
  let design_hub = @UiNative.DesignHub::new()
  hub.set_dimensions({ width: 1280.0, height: 820.0, scale: 2.0, })
  let comp = @StudioApp.studio_app(hub, design_hub~)
  let host = @UiNativeTesting.MockNativeHost::new(
    viewport_w=1280.0,
    viewport_h=820.0,
    scale=2.0,
  )
  let root = @UiNativeReconciler.mount_root(
    host.host_ops(),
    comp,
    (),
    device=hub,
    design_hub~,
    setup_session=fn(sess) { @UiNativeTesting.register_canvas_view(host, sess) },
  )

  // Swatch click in Scales must mount ONLY the inspector (~25 nodes), destroying 0 palette nodes
  host.reset_counters()
  host.click(host.node_by_testid("swatch-Accent-500").unwrap())
  assert_true(host.node_by_testid("swatch-inspector") is Some(_))
  assert_eq(host.destroyed_count(), 0)
  assert_true(host.created_count() < 60)

  // Selecting a different swatch updates inspector in-place without rebuilding palette grid
  host.reset_counters()
  host.click(host.node_by_testid("swatch-Neutral-700").unwrap())
  match root.model().selected_swatch {
    Some((h, sw)) => assert_eq((h, sw.step), ("Neutral", "700"))
    None => fail("expected Neutral 700 swatch selected")
  }
  assert_true(host.destroyed_count() < 15)
  assert_true(host.created_count() < 15)

  // Gallery switch toggle must not create or destroy any host nodes
  root.send(SetTab(Gallery))
  host.reset_counters()
  host.click(host.node_by_testid("gallery-switch").unwrap())
  assert_false(root.model().gallery_switch_autosave)
  assert_eq(host.created_count(), 0)
  assert_eq(host.destroyed_count(), 0)

  // Warm tab switch Gallery -> Scales -> Gallery reuses keep_alive subtrees (0 creates/destroys)
  host.reset_counters()
  root.send(SetTab(Scales))
  root.send(SetTab(Gallery))
  assert_eq(host.created_count(), 0)
  assert_eq(host.destroyed_count(), 0)

  // Theme & dark-mode changes still propagate through memoized subtrees cleanly
  let preview_id = host.node_by_testid("preview-workspace").unwrap()
  let light_bg = host.visuals_of(preview_id).unwrap().view.background
  root.send(SetPreviewDark(true))
  assert_true(root.model().config.is_dark)
  let dark_bg = host.visuals_of(preview_id).unwrap().view.background
  assert_true(light_bg != dark_bg)

  root.dispose()
}

///|
test "Unparked keep_alive tabs restyle accent and radius to match fresh mount" {
  // Direction 1: park Gallery while on Scales, mutate same-mode accent + radius, then unpark Gallery.
  let hub = @UiNative.DeviceHub::new()
  let design_hub = @UiNative.DesignHub::new()
  hub.set_dimensions({ width: 1280.0, height: 820.0, scale: 2.0, })
  let host = @UiNativeTesting.MockNativeHost::new(
    viewport_w=1280.0,
    viewport_h=820.0,
    scale=2.0,
  )
  let root = @UiNativeReconciler.mount_root(
    host.host_ops(),
    @StudioApp.studio_app_with(
      hub,
      design_hub~,
      preset_id="cupertino-glass",
      tab=Scales,
    ),
    (),
    device=hub,
    design_hub~,
    setup_session=fn(sess) { @UiNativeTesting.register_canvas_view(host, sess) },
  )
  root.send(SetTab(Gallery))
  let btn_before = host
    .visuals_of(host.node_by_testid("gallery-primary-btn").unwrap())
    .unwrap().view
  let sw_before = host
    .visuals_of(host.node_by_testid("gallery-switch").unwrap())
    .unwrap().view

  // Park Gallery by returning to Scales, then apply same-mode accent + radius mutations.
  root.send(SetTab(Scales))
  root.send(SetSeedHex("accent", "#e11d48"))
  root.send(SetRadiusStyle("sharp"))
  let copy_rose = host
    .visuals_of(host.node_by_testid("copy-mbt-btn").unwrap())
    .unwrap().view

  // Unpark Gallery and compare against a fresh Gallery mount with identical mutations.
  root.send(SetTab(Gallery))
  let btn_unparked = host
    .visuals_of(host.node_by_testid("gallery-primary-btn").unwrap())
    .unwrap().view
  let sw_unparked = host
    .visuals_of(host.node_by_testid("gallery-switch").unwrap())
    .unwrap().view

  let fresh_gal_hub = @UiNative.DeviceHub::new()
  let fresh_gal_design = @UiNative.DesignHub::new()
  fresh_gal_hub.set_dimensions({ width: 1280.0, height: 820.0, scale: 2.0, })
  let fresh_gal_host = @UiNativeTesting.MockNativeHost::new(
    viewport_w=1280.0,
    viewport_h=820.0,
    scale=2.0,
  )
  let fresh_gal_root = @UiNativeReconciler.mount_root(
    fresh_gal_host.host_ops(),
    @StudioApp.studio_app_with(
      fresh_gal_hub,
      design_hub=fresh_gal_design,
      preset_id="cupertino-glass",
      tab=Gallery,
    ),
    (),
    device=fresh_gal_hub,
    design_hub=fresh_gal_design,
    setup_session=fn(sess) {
      @UiNativeTesting.register_canvas_view(fresh_gal_host, sess)
    },
  )
  fresh_gal_root.send(SetSeedHex("accent", "#e11d48"))
  fresh_gal_root.send(SetRadiusStyle("sharp"))
  let btn_fresh = fresh_gal_host
    .visuals_of(fresh_gal_host.node_by_testid("gallery-primary-btn").unwrap())
    .unwrap().view
  let sw_fresh = fresh_gal_host
    .visuals_of(fresh_gal_host.node_by_testid("gallery-switch").unwrap())
    .unwrap().view
  fresh_gal_root.dispose()

  assert_true(btn_unparked.background != btn_before.background)
  assert_true(sw_unparked.background != sw_before.background)
  assert_eq(btn_unparked.background, btn_fresh.background)
  assert_eq(btn_unparked.corner_radii, btn_fresh.corner_radii)
  assert_eq(sw_unparked.background, sw_fresh.background)

  // Direction 2: Scales is now parked while on Gallery; mutate accent -> green and unpark Scales.
  root.send(SetSeedHex("accent", "#16a34a"))
  root.send(SetTab(Scales))
  let copy_unparked = host
    .visuals_of(host.node_by_testid("copy-mbt-btn").unwrap())
    .unwrap().view

  let fresh_sc_hub = @UiNative.DeviceHub::new()
  let fresh_sc_design = @UiNative.DesignHub::new()
  fresh_sc_hub.set_dimensions({ width: 1280.0, height: 820.0, scale: 2.0, })
  let fresh_sc_host = @UiNativeTesting.MockNativeHost::new(
    viewport_w=1280.0,
    viewport_h=820.0,
    scale=2.0,
  )
  let fresh_sc_root = @UiNativeReconciler.mount_root(
    fresh_sc_host.host_ops(),
    @StudioApp.studio_app_with(
      fresh_sc_hub,
      design_hub=fresh_sc_design,
      preset_id="cupertino-glass",
      tab=Scales,
    ),
    (),
    device=fresh_sc_hub,
    design_hub=fresh_sc_design,
    setup_session=fn(sess) {
      @UiNativeTesting.register_canvas_view(fresh_sc_host, sess)
    },
  )
  fresh_sc_root.send(SetRadiusStyle("sharp"))
  fresh_sc_root.send(SetSeedHex("accent", "#16a34a"))
  let copy_fresh = fresh_sc_host
    .visuals_of(fresh_sc_host.node_by_testid("copy-mbt-btn").unwrap())
    .unwrap().view
  fresh_sc_root.dispose()

  assert_true(copy_unparked.background != copy_rose.background)
  assert_eq(copy_unparked.background, copy_fresh.background)
  assert_eq(copy_unparked.corner_radii, copy_fresh.corner_radii)

  root.dispose()
}
