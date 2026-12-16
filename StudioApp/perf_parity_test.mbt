///|
test "Design Studio real incremental vs forced relayout perf and parity across resizes on Scales and Gallery" {
  fn mount_tab(
    tab : @StudioApp.StudioTab,
  ) -> (
    @UiNative.DeviceHub,
    @UiNativeTesting.MockNativeHost,
    @UiNativeReconciler.MountedNativeRoot[
      Int32,
      @StudioApp.StudioModel,
      @StudioApp.StudioMsg,
    ],
  ) {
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
      @StudioApp.studio_app_with(
        hub,
        design_hub~,
        preset_id="cupertino-glass",
        tab~,
      ),
      (),
      device=hub,
      design_hub~,
      setup_session=fn(sess) {
        @UiNativeTesting.register_canvas_view(host, sess)
      },
    )
    (hub, host, root)
  }

  let viewports : Array[(Double, Double)] = [
    (1280.0, 800.0),
    (960.0, 700.0),
    (1440.0, 900.0),
    (800.0, 600.0),
  ]

  fn bench_tab(
    tab : @StudioApp.StudioTab,
    label : String,
    rounds : Int32,
  ) -> Unit raise {
    let (hub, host, root) = mount_tab(tab)
    let sess = root.session()
    let canvas_cache = @StudioApp.CanvasSyncCache::new()
    @StudioApp.sync_studio_canvases(sess, root.model(), canvas_cache)

    // Parity verification across every resize target before timing
    for vp in viewports {
      host.set_viewport(vp.0, vp.1, scale=2.0)
      sess.relayout()
      @HostTesting.assert_layout_cache_parity(sess)
    }

    // Warm up one cycle so caches & leaf text metrics reflect interactive resizing
    for vp in viewports {
      host.set_viewport(vp.0, vp.1, scale=2.0)
      sess.relayout()
    }

    let passes_before_inc = sess.layout_pass_count()
    let t_inc0 = @env.now()
    let mut r = 0
    while r < rounds {
      for vp in viewports {
        host.set_viewport(vp.0, vp.1, scale=2.0)
        sess.relayout()
      }
      r += 1
    }
    let t_inc1 = @env.now()
    let inc_passes = sess.layout_pass_count() - passes_before_inc
    assert_eq(inc_passes, rounds * viewports.length())

    let passes_before_force = sess.layout_pass_count()
    let t_force0 = @env.now()
    r = 0
    while r < rounds {
      for vp in viewports {
        host.set_viewport(vp.0, vp.1, scale=2.0)
        sess.relayout(force=true)
      }
      r += 1
    }
    let t_force1 = @env.now()
    let force_passes = sess.layout_pass_count() - passes_before_force
    assert_eq(force_passes, rounds * viewports.length())

    // Confirm parity still holds after forced + incremental cycle
    @HostTesting.assert_layout_cache_parity(sess)

    let total_resizes = (rounds * viewports.length()).to_double()
    let inc_ms = (t_inc1 - t_inc0).reinterpret_as_int64().to_double()
    let force_ms = (t_force1 - t_force0).reinterpret_as_int64().to_double()
    let inc_us = inc_ms * 1000.0 / total_resizes
    let force_us = force_ms * 1000.0 / total_resizes
    let speedup = if inc_ms > 0.0 { force_ms / inc_ms } else { 1.0 }
    println(
      "STUDIO_PERF_RELAYOUT[\{label}]: nodes=\{sess.node_count()} resizes=\{rounds * viewports.length()} inc_ms=\{inc_ms} force_ms=\{force_ms} inc_us=\{inc_us} force_us=\{force_us} speedup=\{speedup}x parity=0_diffs",
    )

    ignore(hub)
    root.dispose()
  }

  bench_tab(@StudioApp.StudioTab::Scales, "Scales", 8)
  bench_tab(@StudioApp.StudioTab::Gallery, "Gallery", 8)
}
