///|
test "Design Studio macOS AppKit headless full-app render + light_audit + layout parity + InputTape + RGBA telemetry" {
  let surface = @UiAppKit.AppKitSurface::new_headless(
    width=1280.0,
    height=800.0,
  )
  let hub = @UiNative.DeviceHub::new()
  let design_hub = @UiNative.DesignHub::new()
  hub.set_dimensions({ width: 1280.0, height: 800.0, scale: 2.0, })
  let root = @UiNativeReconciler.mount_root(
    surface.host_ops(),
    @StudioApp.studio_app_with(
      hub,
      design_hub~,
      preset_id="cupertino-glass",
      tab=Gallery,
    ),
    (),
    device=hub,
    design_hub~,
    setup_session=fn(sess) { @UiAppKit.register_canvas_view(surface, sess) },
  )
  let sess = root.session()
  let canvas_cache = @StudioApp.CanvasSyncCache::new()
  @StudioApp.sync_studio_canvases(sess, root.model(), canvas_cache)

  // 1) Automated craft audit + exact layout cache parity on real AppKit view tree
  let rep_gal = @HostTesting.light_audit(sess)
  assert_eq(rep_gal.unseen_press_faults.length(), 0)
  assert_eq(rep_gal.unnamed_press_faults.length(), 0)
  @HostTesting.assert_layout_cache_parity(sess)

  // 2) InputTape interaction sequence across real AppKit Studio controls
  let tape = @HostTesting.InputTape::new()
  tape.click("gallery-switch")
  tape.edit("gallery-input", "AppKit Audit")
  tape.click("view-tab-showcase")
  tape.click("showcase-window-active-switch")
  tape.click("view-tab-gallery")
  assert_eq(tape.replay(sess), 5)
  @StudioApp.sync_studio_canvases(sess, root.model(), canvas_cache)
  @HostTesting.assert_layout_cache_parity(sess)
  assert_false(root.model().gallery_switch_autosave)
  assert_false(root.model().showcase_window_active)

  // 3) Real offscreen AppKit render -> Retina NSBitmapImageRep RGBA pixel verification & PNG capture
  let rv = surface.root_nsview()
  rv.layout_subtree_if_needed()
  let bounds = rv.bounds()
  let img_rep = rv.bitmap_image_rep_for_caching_display_in_rect(bounds).unwrap()
  rv.cache_display_in_rect(bounds, to_bitmap_image_rep=img_rep)
  let (px_w, px_h, rgba) = img_rep.to_rgba_bytes().unwrap()
  assert_eq(px_w, 2560)
  assert_eq(px_h, 1600)
  assert_eq(rgba.length(), px_w * px_h * 4)

  let r0 = rgba[0].to_int()
  let g0 = rgba[1].to_int()
  let b0 = rgba[2].to_int()
  let mut non_uniform = 0
  let total = px_w * px_h
  let mut p = 0
  while p < total {
    let off = p * 4
    if rgba[off + 3].to_int() > 0 &&
      (
        rgba[off].to_int() != r0 ||
        rgba[off + 1].to_int() != g0 ||
        rgba[off + 2].to_int() != b0
      ) {
      non_uniform += 1
    }
    p += 1
  }
  assert_true(non_uniform > 50000)

  let png_path = "/tmp/design_studio_audit.png"
  assert_true(surface.capture_window_png(png_path))
  let audit_summary = rep_gal.format_summary()
  println(
    "STUDIO_APPKIT_RENDER: px=\{px_w}x\{px_h} non_uniform_px=\{non_uniform}/\{total} nodes=\{sess.node_count()} gallery_audit=\{audit_summary}",
  )

  root.dispose()
  surface.close()
}
