///|
test "Design Studio real full-app light_audit, layout cache parity across resizes/tabs, and InputTape replay" {
  fn mount_studio(
    w : Double,
    h : Double,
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
    hub.set_dimensions({ width: w, height: h, scale: 2.0, })
    let host = @UiNativeTesting.MockNativeHost::new(
      viewport_w=w,
      viewport_h=h,
      scale=2.0,
    )
    let root = @UiNativeReconciler.mount_root(
      host.host_ops(),
      @StudioApp.studio_app(hub, design_hub~),
      (),
      device=hub,
      design_hub~,
      setup_session=fn(sess) {
        @UiNativeTesting.register_canvas_view(host, sess)
      },
    )
    (hub, host, root)
  }

  let (hub_a, host_a, root_a) = mount_studio(1280.0, 800.0)
  let sess_a = root_a.session()

  fn check_view(
    sess : @UiHost.UiHostSession[Int32],
    label : String,
  ) -> @UiNativeTesting.UiCraftAuditReport raise {
    let rep = @UiNativeTesting.light_audit(sess)
    @UiNativeTesting.assert_layout_cache_parity(sess)
    assert_eq(rep.unseen_press_faults.length(), 0)
    assert_eq(rep.unnamed_press_faults.length(), 0)
    println(
      "STUDIO_AUDIT[\{label}]: nodes=\{sess.node_count()} \{rep.format_summary()} parity=0_diffs",
    )
    rep
  }

  // 1) Initial Scales tab
  let _ = check_view(sess_a, "scales@1280x800")

  // 2) Gallery tab (post-fix: 0 unnamed_press faults, 0 unseen_press faults)
  host_a.click(host_a.node_by_testid("view-tab-gallery").unwrap())
  let _ = check_view(sess_a, "gallery@1280x800")

  // 3) Showcase tab (agent + dashboard)
  host_a.click(host_a.node_by_testid("view-tab-showcase").unwrap())
  let _ = check_view(sess_a, "showcase-agent@1280x800")
  root_a.send(ShowcaseSetScreen("dashboard"))
  let _ = check_view(sess_a, "showcase-dash@1280x800")

  // 4) Switch back to Scales + verify multi-resize incremental relayout parity
  host_a.click(host_a.node_by_testid("view-tab-scales").unwrap())
  host_a.click(host_a.node_by_testid("preset-vaporwave-pixel").unwrap())
  let _ = check_view(sess_a, "scales-tokyo@1280x800")

  host_a.set_viewport(960.0, 700.0, scale=2.0)
  hub_a.set_dimensions({ width: 960.0, height: 700.0, scale: 2.0, })
  sess_a.relayout()
  let _ = check_view(sess_a, "scales-tokyo@960x700")

  host_a.set_viewport(1440.0, 900.0, scale=2.0)
  hub_a.set_dimensions({ width: 1440.0, height: 900.0, scale: 2.0, })
  sess_a.relayout()
  let _ = check_view(sess_a, "scales-tokyo@1440x900")

  // 5) Record deterministic InputTape across real Studio tabs/controls & resizes
  let (hub_rec, host_rec, root_rec) = mount_studio(1280.0, 800.0)
  let sess_rec = root_rec.session()
  let tape = @UiNativeTesting.InputTape::new()
  let unsub = tape.record(sess_rec, device_hub=hub_rec)

  host_rec.click(host_rec.node_by_testid("preset-vaporwave-pixel").unwrap())
  host_rec.click(host_rec.node_by_testid("swatch-Accent-500").unwrap())
  host_rec.edit_text(
    host_rec.node_by_testid("token-filter-input").unwrap(),
    "accent",
  )
  host_rec.click(host_rec.node_by_testid("view-tab-gallery").unwrap())
  host_rec.edit_text(
    host_rec.node_by_testid("gallery-input").unwrap(),
    "studio-audit",
  )
  host_rec.click(host_rec.node_by_testid("gallery-switch").unwrap())
  host_rec.click(host_rec.node_by_testid("view-tab-showcase").unwrap())
  host_rec.click(
    host_rec.node_by_testid("showcase-window-active-switch").unwrap(),
  )
  host_rec.set_viewport(960.0, 700.0, scale=2.0)
  hub_rec.set_dimensions({ width: 960.0, height: 700.0, scale: 2.0, })
  sess_rec.relayout()
  host_rec.set_viewport(1440.0, 900.0, scale=2.0)
  hub_rec.set_dimensions({ width: 1440.0, height: 900.0, scale: 2.0, })
  sess_rec.relayout()
  unsub()
  assert_eq(tape.length(), 10)
  @UiNativeTesting.assert_layout_cache_parity(sess_rec)

  // Replay recorded InputTape on a fresh StudioApp mount -> exact parity
  let (hub_rep, host_rep, root_rep) = mount_studio(1280.0, 800.0)
  let sess_rep = root_rep.session()
  let applied = tape.replay_mock(host_rep, sess_rep)
  assert_eq(applied, 10)
  let m_rec = root_rec.model()
  let m_rep = root_rep.model()
  assert_eq(m_rep.active_preset_id, m_rec.active_preset_id)
  assert_eq(m_rep.token_filter, m_rec.token_filter)
  assert_eq(m_rep.gallery_input, m_rec.gallery_input)
  assert_eq(m_rep.gallery_switch_autosave, m_rec.gallery_switch_autosave)
  assert_eq(m_rep.showcase_window_active, m_rec.showcase_window_active)
  assert_eq(m_rep.active_tab, m_rec.active_tab)
  let rep_after = check_view(sess_rep, "replayed@1440x900")
  ignore(hub_rep)
  ignore(rep_after)

  let tab_str = match m_rep.active_tab {
    @StudioApp.StudioTab::Scales => "Scales"
    @StudioApp.StudioTab::Gallery => "Gallery"
    @StudioApp.StudioTab::Showcase => "Showcase"
  }
  println(
    "STUDIO_INPUT_TAPE: steps=\{tape.length()} applied=\{applied} preset=\{m_rep.active_preset_id} tab=\{tab_str} autosave=\{m_rep.gallery_switch_autosave} win_active=\{m_rep.showcase_window_active}",
  )

  root_a.dispose()
  root_rec.dispose()
  root_rep.dispose()
}
