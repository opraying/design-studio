///|
/// Headless Dual-Mode DevTools E2E test (`native+js`) on real full `StudioApp`:
/// attaches `UiHostDevtools` with `@Fabric.WorkMeter`, drives a multi-step
/// `@HostTesting.InputTape` across Gallery & Showcase, checks `step_frame`,
/// `run_audit`, `check_layout_parity`, `Diagnostics(ExportMetrics)` JSON, and
/// `DevStats` over `RpcPipes`.

///|
fn studio_call_rpc_exit(
  pipes : @rpc.RpcPipes,
  handle : Int32,
  req_id : String,
  tag : String,
  payload : Bytes,
) -> Result[Bytes, String] {
  let wire : @rpc.RpcWireMessage = @rpc.RpcWireMessage::Request({
    id: String(req_id),
    tag,
    payload,
    headers: [],
    is_notification: false,
    trace_id: None,
    span_id: None,
    sampled: None,
  })
  let frame = match wire.encode() {
    Err(e) => return Err("encode request \{tag}: \{e}")
    Ok(b) => b
  }
  if !pipes.send(handle, frame) {
    return Err("send \{tag} failed: \{pipes.last_error()}")
  }
  match pipes.poll(handle, 0.0) {
    Data(bytes) => {
      let parser = @rpc.FrameParser::default()
      let frames = match parser.feed(bytes) {
        Err(e) => return Err("parse reply \{tag}: \{e}")
        Ok(fs) => fs
      }
      if frames.length() < 1 {
        return Err("empty reply frames for \{tag}")
      }
      match @rpc.RpcWireMessage::decode(frames[0]) {
        Ok(@rpc.RpcWireMessage::Exit(_, hole)) => Ok(hole)
        Ok(_) => Err("expected Exit wire message for \{tag}")
        Err(e) => Err("decode reply \{tag}: \{e}")
      }
    }
    Empty => Err("poll \{tag}: Empty")
    Closed => Err("poll \{tag}: Closed")
    Failed(e) => Err("poll \{tag}: Failed(\{e})")
  }
}

///|
test "Design Studio headless UiHostDevtools E2E: InputTape, step_frame, audit, parity, WorkMeter, Diagnostics & DevStats" {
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

  let wm = @Fabric.WorkMeter::new(enabled=true)
  wm.begin_seg_at(1000L)
  wm.record_layout_frame(rebuilt=true, repainted=true)
  wm.record_quiet_frame()
  ignore(wm.end_seg_at(1250L))

  let agent = @devtools.UiHostDevtools::new(
    sess,
    app_id="design-studio",
    app_name="Design Studio",
    platform="headless",
    work_meter=Some(wm),
  )

  // Drive a real multi-step InputTape through UiHostDevtools
  let tape = @HostTesting.InputTape::new()
  tape.click("view-tab-gallery")
  tape.click("preset-vaporwave-pixel")
  tape.click("gallery-switch")
  tape.click("view-tab-showcase")
  tape.click("showcase-window-active-switch")
  let applied = agent.dispatch_input_tape(tape)
  assert_eq(applied, 5)
  assert_eq(root.model().active_preset_id, "vaporwave-pixel")
  assert_false(root.model().gallery_switch_autosave)
  assert_false(root.model().showcase_window_active)

  // Step frame + craft audit + layout cache parity
  let snap = agent.step_frame(dt_ms=16.6667)
  assert_true(snap.node_count > 1000)

  let audit = agent.run_audit(highlight_first=false)
  assert_eq(audit.unseen_press_faults.length(), 0)
  assert_eq(audit.unnamed_press_faults.length(), 0)

  let parity = agent.check_layout_parity()
  assert_eq(parity.length(), 0)

  // Extended craft audit + cross-frame SizesSteadyAudit
  host.focus(host.node_by_testid("view-tab-showcase").unwrap(), true)
  let ext_audit = agent.run_extended_audit(highlight_first=false)
  assert_eq(ext_audit.light.scroll_faults.length(), 0)
  assert_eq(ext_audit.light.unseen_press_faults.length(), 0)
  assert_eq(ext_audit.light.unnamed_press_faults.length(), 0)
  assert_eq(ext_audit.contrast_faults.length(), 0)
  assert_eq(ext_audit.unasked_faults.length(), 0)
  assert_eq(ext_audit.focus_visible_faults.length(), 0)

  let _ = agent.check_sizes_steady(t_ms=100.0, input_active=true)
  let _ = agent.step_frame(dt_ms=16.6667)
  let steady_summary = agent.check_sizes_steady(
    t_ms=116.6667,
    input_active=false,
  )
  assert_eq(steady_summary.total_faults, 0)

  // Verify secret redaction across @devtools helpers, Diagnostics, and WatchTrees
  assert_true(@devtools.is_sensitive_key("token"))
  assert_true(@devtools.is_sensitive_key("Authorization"))
  assert_true(@devtools.is_sensitive_key("api_key"))
  assert_false(@devtools.is_sensitive_key("studio.preset"))
  assert_eq(
    @devtools.redact_sensitive_value(
      "token",
      @Reactive.Redacted::new("raw_studio_helper_tok"),
    ),
    "[redacted]",
  )
  let scrubbed_pairs = @devtools.redact_sensitive_pairs([
    ("token", "raw_pair_tok"),
    ("password", "raw_pair_pw"),
    ("studio.preset", "vaporwave-pixel"),
  ])
  assert_eq(scrubbed_pairs[0].1, "[redacted]")
  assert_eq(scrubbed_pairs[1].1, "[redacted]")
  assert_eq(scrubbed_pairs[2].1, "vaporwave-pixel")

  // Verify Diagnostics snapshots (ExportMetrics, HostJournal, RuntimeConfiguration)
  let diag = agent.diagnostics()
  diag.set_metric_entry("token", "raw_studio_metric_tok")
  diag.record_journal_entry("password", "raw_studio_journal_pw")
  diag.set_config_entry("api_key", "raw_studio_cfg_key")
  diag.set_config_entry("studio.preset", "vaporwave-pixel")
  let target_id = host.node_by_testid("view-tab-showcase").unwrap()
  agent.set_node_attrs(target_id, [
    ("token", "raw_studio_attr_tok"),
    ("cookie", "sid=raw_studio_cookie"),
    ("studio.tab", "showcase"),
  ])
  agent.sync_frame(2L)

  let metrics_json = @devtools.Diagnostics::snapshot(diag, ExportMetrics).unwrap()
  assert_false(metrics_json.contains("raw_studio_metric_tok"))
  assert_true(metrics_json.contains("[redacted]"))
  assert_true(metrics_json.contains("\"telemetry\":"))
  assert_true(metrics_json.contains("\"workMeter\":"))
  assert_true(metrics_json.contains("\"nodeCount\":"))
  assert_true(metrics_json.contains("\"unseenPress\":0"))
  assert_true(metrics_json.contains("\"unnamedPress\":0"))
  assert_true(metrics_json.contains("\"parityDiffs\":0"))

  let journal_json = @devtools.Diagnostics::snapshot(diag, HostJournal).unwrap()
  assert_false(journal_json.contains("raw_studio_journal_pw"))
  assert_true(journal_json.contains("[redacted]"))

  let config_json = @devtools.Diagnostics::snapshot(diag, RuntimeConfiguration).unwrap()
  assert_false(config_json.contains("raw_studio_cfg_key"))
  assert_true(config_json.contains("[redacted]"))
  assert_true(config_json.contains("vaporwave-pixel"))

  // Verify WatchTrees over RpcPipes scrubs node secret attrs
  let panel_h = agent.pipes().open(@devtools.rpc_panel_endpoint).unwrap()
  let watch_payload = @rpc.schema_binary_encode_layout(
    @devtools.watch_trees_request(),
    @rpc.SchemaBinaryValue::Rec([
      (@devtools.native_fid("kind"), @rpc.SchemaBinaryValue::Str("layout")),
    ]),
  ).unwrap()
  let watch_wire : @rpc.RpcWireMessage = @rpc.RpcWireMessage::Request({
    id: String("wt-studio-1"),
    tag: "WatchTrees",
    payload: watch_payload,
    headers: [],
    is_notification: false,
    trace_id: None,
    span_id: None,
    sampled: None,
  })
  assert_true(agent.pipes().send(panel_h, watch_wire.encode().unwrap()))
  let watch_parser = @rpc.FrameParser::default()
  let mut watch_saw_safe = false
  let mut watch_saw_redacted = false
  for _step = 0; _step < 16; _step = _step + 1 {
    match agent.pipes().poll(panel_h, 0.0) {
      Data(bytes) =>
        for frame in watch_parser.feed(bytes).unwrap() {
          match @rpc.RpcWireMessage::decode(frame).unwrap() {
            @rpc.RpcWireMessage::Chunk(_, chunk_bytes) =>
              match
                @rpc.schema_binary_decode_layout(
                  @devtools.trees_watch_trees_chunk(),
                  chunk_bytes,
                ) {
                Ok(@rpc.SchemaBinaryValue::Arr(chunks)) =>
                  for ch in chunks {
                    match ch {
                      @rpc.SchemaBinaryValue::Rec(cp) =>
                        match
                          @rpc.schema_binary_rec_get(
                            cp,
                            @devtools.native_fid("nodes"),
                          ) {
                          Some(@rpc.SchemaBinaryValue::Arr(nodes)) =>
                            for node in nodes {
                              match node {
                                @rpc.SchemaBinaryValue::Rec(np) =>
                                  match
                                    @rpc.schema_binary_rec_get(
                                      np,
                                      @devtools.native_fid("attrs"),
                                    ) {
                                    Some(@rpc.SchemaBinaryValue::Arr(attrs)) =>
                                      for a in attrs {
                                        match a {
                                          @rpc.SchemaBinaryValue::Rec(ap) => {
                                            let k = match
                                              @rpc.schema_binary_rec_get(
                                                ap,
                                                @devtools.native_fid("name"),
                                              ) {
                                              Some(
                                                @rpc.SchemaBinaryValue::Variant(
                                                  2,
                                                  @rpc.SchemaBinaryValue::Str(s),
                                                ),
                                              )
                                              | Some(
                                                @rpc.SchemaBinaryValue::Str(s),
                                              ) => s
                                              _ => ""
                                            }
                                            let v = match
                                              @rpc.schema_binary_rec_get(
                                                ap,
                                                @devtools.native_fid("value"),
                                              ) {
                                              Some(
                                                @rpc.SchemaBinaryValue::Variant(
                                                  2,
                                                  @rpc.SchemaBinaryValue::Str(s),
                                                ),
                                              )
                                              | Some(
                                                @rpc.SchemaBinaryValue::Str(s),
                                              ) => s
                                              _ => ""
                                            }
                                            assert_false(
                                              v.contains("raw_studio_attr_tok"),
                                            )
                                            assert_false(
                                              v.contains("raw_studio_cookie"),
                                            )
                                            if (k == "token" || k == "cookie") &&
                                              v == "[redacted]" {
                                              watch_saw_redacted = true
                                            }
                                            if k == "studio.tab" &&
                                              v == "showcase" {
                                              watch_saw_safe = true
                                            }
                                          }
                                          _ => ()
                                        }
                                      }
                                    _ => ()
                                  }
                                _ => ()
                              }
                            }
                          _ => ()
                        }
                      _ => ()
                    }
                  }
                _ => ()
              }
            @rpc.RpcWireMessage::Exit(_, _) => break
            _ => ()
          }
        }
      Empty => break
      Closed | Failed(_) => break
    }
  }
  assert_true(watch_saw_redacted)
  assert_true(watch_saw_safe)

  // Verify ProtocolStats via DevStats over RpcPipes
  let hub_h = agent.pipes().open(@devtools.rpc_hub_endpoint).unwrap()
  let empty_payload = @rpc.schema_binary_encode_layout(
    @rpc.SchemaBinaryLayout::Undefined,
    @rpc.SchemaBinaryValue::Undefined,
  ).unwrap()
  let stats_hole = studio_call_rpc_exit(
    agent.pipes(),
    hub_h,
    "st-1",
    "DevStats",
    empty_payload,
  ).unwrap()
  let seen : Map[String, String] = Map([])
  match
    @rpc.schema_binary_decode_layout(
      @devtools.stats_dev_stats_exit(),
      stats_hole,
    ) {
    Ok(@rpc.SchemaBinaryValue::ExitOk(@rpc.SchemaBinaryValue::Rec(pairs))) =>
      match @rpc.schema_binary_rec_get(pairs, @devtools.native_fid("entries")) {
        Some(@rpc.SchemaBinaryValue::Arr(entries)) =>
          for e in entries {
            match e {
              @rpc.SchemaBinaryValue::Rec(ep) =>
                match
                  (
                    @rpc.schema_binary_rec_get(ep, @devtools.native_fid("key")),
                    @rpc.schema_binary_rec_get(
                      ep,
                      @devtools.native_fid("value"),
                    ),
                  ) {
                  (
                    Some(@rpc.SchemaBinaryValue::Str(k)),
                    Some(@rpc.SchemaBinaryValue::Str(v)),
                  ) => seen.set(k, v)
                  _ => ()
                }
              _ => ()
            }
          }
        _ => fail("expected entries in DevStats Exit")
      }
    _ => fail("expected ExitOk from DevStats")
  }
  assert_eq(seen.get("nodes"), Some(sess.node_count().to_string()))
  assert_true(seen.get("layout_passes") is Some(_))
  assert_eq(seen.get("audit.unseen_press"), Some("0"))
  assert_eq(seen.get("audit.unnamed_press"), Some("0"))
  assert_eq(seen.get("audit.parity_diffs"), Some("0"))

  let tel = agent.telemetry()
  println(
    "STUDIO_DEVTOOLS_TELEMETRY: nodes=\{tel.node_count} layout_passes=\{tel.layout_pass_count} work_segs=\{tel.work_segs} work_quiet=\{tel.work_quiet_frames} unseen_press=\{tel.unseen_press} unnamed_press=\{tel.unnamed_press} parity_diffs=\{tel.parity_diffs} ext_contrast=\{ext_audit.contrast_faults.length()} ext_unasked=\{ext_audit.unasked_faults.length()} ext_focus=\{ext_audit.focus_visible_faults.length()} steady_faults=\{steady_summary.total_faults} redacted_ok=\{watch_saw_redacted && watch_saw_safe}",
  )

  agent.detach()
  root.dispose()
}
