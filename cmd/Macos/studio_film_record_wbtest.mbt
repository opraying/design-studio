///|
test "Design Studio macOS AppKit 6-frame FilmRecorder offscreen capture + pixel diffs + craft parity" {
  let out_dir = @env.get_env_var("STUDIO_FILM_OUT").unwrap_or(
    "/tmp/studio_film_out",
  )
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
      tab=Scales,
    ),
    (),
    device=hub,
    design_hub~,
    setup_session=fn(sess) { @UiAppKit.register_canvas_view(surface, sess) },
  )
  let sess = root.session()
  let canvas_cache = @StudioApp.CanvasSyncCache::new()
  let film = @HostAppKitTesting.AppKitFilmRecorder::new(surface, sess, out_dir~)

  fn sync_and_capture(
    label : String,
    dt_ms : Double,
  ) -> @HostTesting.FilmFrameReport raise {
    @StudioApp.sync_studio_canvases(sess, root.model(), canvas_cache)
    let fr = film.capture_frame(label, dt_ms~).unwrap()
    assert_eq(fr.parity_diffs, 0)
    if fr.unseen_press > 0 {
      let uf = @HostTesting.unseen_press_faults(sess)
      for u in uf {
        println("FILM_UNSEEN_FAULT[\{label}]: \{u}")
      }
    }
    assert_eq(fr.unseen_press, 0)
    assert_eq(fr.unnamed_press, 0)
    assert_true(fr.non_uniform_pixels > 50000)
    fr
  }

  // frame_000: Scales · Light · Apple HIG (1280x800)
  let f0 = sync_and_capture("Scales · Light · Apple HIG (1280x800)", 0.0)
  assert_eq(f0.index, 0)

  // frame_001: Scales · Dark · Apple HIG (1280x800)
  root.send(SetPreviewDark(true))
  let f1 = sync_and_capture("Scales · Dark · Apple HIG (1280x800)", 16.0)
  assert_true(f1.changed_pixels > 10000)

  // frame_002: Gallery · Light · Apple HIG (1280x800)
  root.send(SetPreviewDark(false))
  root.send(SetTab(Gallery))
  let f2 = sync_and_capture("Gallery · Light · Apple HIG (1280x800)", 16.0)
  assert_true(f2.changed_pixels > 10000)

  // frame_003: Gallery · Light · Tokyo 90s (1280x800)
  root.send(SelectPreset("vaporwave-pixel"))
  let f3 = sync_and_capture("Gallery · Light · Tokyo 90s (1280x800)", 16.0)
  assert_true(f3.changed_pixels > 10000)

  // frame_004: Showcase · Dark · Cartridge (1280x800)
  root.send(SelectPreset("joyful-tactile"))
  root.send(SetPreviewDark(true))
  root.send(SetTab(Showcase))
  let f4 = sync_and_capture("Showcase · Dark · Cartridge (1280x800)", 16.0)
  assert_true(f4.changed_pixels > 10000)

  // frame_005: Showcase · Dark · Resize (960x700)
  hub.set_dimensions({ width: 960.0, height: 700.0, scale: 2.0, })
  root.flush()
  assert_eq(root.model().viewport_w, 960.0)
  film.resize(960.0, 700.0)
  let f5 = sync_and_capture("Showcase · Dark · Resize (960x700)", 16.0)
  assert_eq(f5.width, 960.0)
  assert_eq(f5.height, 700.0)
  assert_true(f5.changed_pixels > 10000)

  assert_true(film.write_report())
  let rep = film.report()
  assert_eq(rep.total_frames, 6)
  assert_eq(rep.total_parity_diffs, 0)
  println(
    "STUDIO_FILM_SUMMARY: dir=\{out_dir} frames=\{rep.total_frames} total_parity_diffs=\{rep.total_parity_diffs} f0_non_uniform=\{f0.non_uniform_pixels} f1_changed=\{f1.changed_pixels} f2_changed=\{f2.changed_pixels} f3_changed=\{f3.changed_pixels} f4_changed=\{f4.changed_pixels} f5_changed=\{f5.changed_pixels}",
  )

  root.dispose()
  surface.close()
}
