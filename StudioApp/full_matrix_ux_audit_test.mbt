///|
test "Design Studio 16-preset x Light/Dark x viewport full UX matrix audit" {
  let hub = @UiNative.DeviceHub::new()
  let design_hub = @UiNative.DesignHub::new()
  hub.set_dimensions({ width: 1280.0, height: 800.0, scale: 2.0, })
  let host = @UiNativeTesting.MockNativeHost::new(
    viewport_w=1280.0,
    viewport_h=800.0,
    scale=2.0,
  )
  let root = @UiNativeReconciler.mount_root(
    host.host_ops(),
    @StudioApp.studio_app(hub, design_hub~),
    (),
    device=hub,
    design_hub~,
    setup_session=fn(sess) { @UiNativeTesting.register_canvas_view(host, sess) },
  )
  let sess = root.session()
  let presets = @StudioCore.builtin_presets()
  assert_true(presets.length() >= 8)
  let tabs : Array[(@StudioApp.StudioTab, String)] = [
    (Scales, "scales"),
    (Gallery, "gallery"),
    (Showcase, "showcase"),
  ]
  let viewports : Array[(Double, Double, String)] = [
    (1280.0, 800.0, "1280x800"),
    (800.0, 600.0, "800x600"),
  ]
  let mut cells = 0
  let mut total_scroll = 0
  let mut total_unseen = 0
  let mut total_unnamed = 0
  let mut total_contrast = 0
  let mut total_unasked = 0
  let mut total_focus = 0
  let mut total_layout = 0
  let mut total_parity = 0
  let steady_audit = @HostTesting.SizesSteadyAudit::new()
  let mut steady_t_ms = 0.0
  steady_t_ms += 16.6667
  assert_eq(steady_audit.step(sess, steady_t_ms, input_active=true).length(), 0)
  for vp in viewports {
    let (vw, vh, vp_name) = vp
    host.set_viewport(vw, vh, scale=2.0)
    hub.set_dimensions({ width: vw, height: vh, scale: 2.0, })
    root.send(ViewportResized(vw))
    sess.relayout()
    steady_t_ms += 16.6667
    let _ = steady_audit.step(sess, steady_t_ms, input_active=true)
    for preset in presets {
      root.send(SelectPreset(preset.id))
      for is_dark in [false, true] {
        // Set both preview and studio chrome dark mode cleanly.
        root.send(SetPreviewDark(!is_dark))
        root.send(ToggleStudioDark)
        let mode_name = if is_dark { "dark" } else { "light" }
        for t in tabs {
          let (tab, tab_name) = t
          root.send(SetTab(tab))
          let focus_tid = if is_dark {
            "theme-name-input"
          } else {
            "view-tab-\{tab_name}"
          }
          host.focus(host.node_by_testid(focus_tid).unwrap(), true)
          let cell_label = "\{preset.id}/\{mode_name}/\{tab_name}@\{vp_name}"
          // Deliberate transition frame (preset/dark-mode/tab change) captured under input_active=true;
          // subsequent settled frames must hold steady layout boxes with zero exemptions.
          steady_t_ms += 16.6667
          let _ = steady_audit.step(sess, steady_t_ms, input_active=true)
          for _settled_i = 0; _settled_i < 2; _settled_i = _settled_i + 1 {
            ignore(sess.advance_frame_ms(16.6667))
            sess.relayout()
            steady_t_ms += 16.6667
            let sf = steady_audit.step(sess, steady_t_ms, input_active=false)
            if sf.length() > 0 {
              fail(
                "SizesSteadyAudit fault in \{cell_label} settled frame: \{sf[0]}",
              )
            }
          }
          let rep = @HostTesting.light_audit(sess)
          let cf = @HostTesting.contrast_faults(sess, min_ratio=3.0)
          let uf = @HostTesting.unasked_frame_faults(sess)
          let ff = @HostTesting.focus_visible_faults(sess)
          let pd = @HostTesting.layout_cache_parity_diffs(sess)
          cells = cells + 1
          total_scroll = total_scroll + rep.scroll_faults.length()
          total_unseen = total_unseen + rep.unseen_press_faults.length()
          total_unnamed = total_unnamed + rep.unnamed_press_faults.length()
          total_contrast = total_contrast + cf.length()
          total_unasked = total_unasked + uf.length()
          total_focus = total_focus + ff.length()
          total_parity = total_parity + pd.length()
          for f in rep.layout_faults {
            let is_ambient = (
                f.testid == "gallery-canvas" ||
                f.testid == "gallery-texture" ||
                f.testid == "showcase-canvas" ||
                f.testid == "showcase-texture"
              ) &&
              f.kind ==
              @HostTesting.UiCraftFaultKind::LayoutGeometry(OutOfBoundsChild)
            if !is_ambient {
              total_layout = total_layout + 1
              fail("Unexpected layout fault in \{cell_label}: \{f}")
            }
          }
          if rep.scroll_faults.length() > 0 {
            fail("Scroll fault in \{cell_label}: \{rep.scroll_faults[0]}")
          }
          if rep.unseen_press_faults.length() > 0 {
            fail(
              "Unseen press fault in \{cell_label}: \{rep.unseen_press_faults[0]}",
            )
          }
          if rep.unnamed_press_faults.length() > 0 {
            fail(
              "Unnamed press fault in \{cell_label}: \{rep.unnamed_press_faults[0]}",
            )
          }
          if cf.length() > 0 {
            fail("Contrast fault in \{cell_label}: \{cf[0]}")
          }
          if uf.length() > 0 {
            fail("Unasked frame fault in \{cell_label}: \{uf[0]}")
          }
          if ff.length() > 0 {
            fail("Focus visibility fault in \{cell_label}: \{ff[0]}")
          }
          if pd.length() > 0 {
            fail("Layout parity diff in \{cell_label}: \{pd.length()} diffs")
          }
        }
      }
    }
  }
  @HostTesting.assert_quiet_at_rest(sess)
  @HostTesting.assert_layout_cache_parity(sess)
  let total_steady = steady_audit.faults().length()
  assert_eq(total_steady, 0)
  assert_eq(total_scroll, 0)
  assert_eq(total_unseen, 0)
  assert_eq(total_unnamed, 0)
  assert_eq(total_contrast, 0)
  assert_eq(total_unasked, 0)
  assert_eq(total_focus, 0)
  assert_eq(total_layout, 0)
  assert_eq(total_parity, 0)
  println(
    "STUDIO_UX_MATRIX: presets=\{presets.length()} cells=\{cells} scroll=\{total_scroll} unseen=\{total_unseen} unnamed=\{total_unnamed} contrast=\{total_contrast} unasked=\{total_unasked} focus=\{total_focus} layout=\{total_layout} parity=\{total_parity} steady_faults=\{total_steady}",
  )
  root.dispose()
}
