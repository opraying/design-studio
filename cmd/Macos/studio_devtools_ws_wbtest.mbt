///|
/// macOS Native Loopback WebSocket DevTools E2E test on live `AppKitSurface` +
/// real full `StudioApp`: wraps `AppKitSurface` in `AppKitServeFrameSource`,
/// attaches `UiHostDevtools`, runs `run_audit`, `check_layout_parity`,
/// `capture_film_step`, and verifies `Hello`, `WatchTrees`, `Capture` (real PNG
/// frame bytes), and `Diagnostics(ExportMetrics)` over loopback `127.0.0.1` WS.

///|
/// Loopback WebSocket RPC helper for `LiveDesignStudioDevtools` / `WsDevtoolsServer`
fn[Node] studio_ws_call_until_exit(
  server : @devtools.WsDevtoolsServer[Node],
  client : @devtools.WsDevtoolsClient,
  req_id : String,
  tag : String,
  payload : Bytes,
) -> Result[Array[@rpc.RpcWireMessage], String] {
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
    Err(e) => return Err("encode \{tag}: \{e}")
    Ok(b) => b
  }
  match client.send_wire_frame(frame) {
    Err(e) => return Err("send \{tag}: \{e}")
    Ok(_) => ()
  }
  let replies : Array[@rpc.RpcWireMessage] = []
  let mut spins = 0
  while spins < 2000 {
    spins = spins + 1
    let _ = server.poll()
    let raw = match client.poll_wire_frames() {
      Err(e) => return Err("poll \{tag}: \{e}")
      Ok(fs) => fs
    }
    let mut got_exit = false
    for f in raw {
      match @rpc.RpcWireMessage::decode(f) {
        Err(e) => return Err("decode \{tag}: \{e}")
        Ok(m) => {
          replies.push(m)
          if m is @rpc.RpcWireMessage::Exit(_, _) {
            got_exit = true
          }
        }
      }
    }
    if got_exit {
      return Ok(replies)
    }
  }
  Err("timeout waiting for Exit from \{tag}")
}

///|
fn publish_iosurface_stats(
  iosurface_pub : @UiAppKit.AppKitIOSurfacePublisher,
  surface : @UiAppKit.AppKitSurface,
  agent : @devtools.UiHostDevtools[Int32],
) -> @UiAppKit.AppKitIOSurfaceFrame? {
  match iosurface_pub.publish_window(surface) {
    Some(frame) => {
      let sid = frame.surface_id.to_string()
      let ssz = "\{frame.pixel_width}x\{frame.pixel_height}"
      let sseed = frame.seed.to_string()
      @devtools.protocol_stats_set_entry("iosurface_id", sid)
      @devtools.protocol_stats_set_entry("iosurface_size", ssz)
      @devtools.protocol_stats_set_entry("iosurface_seed", sseed)
      let diag = agent.diagnostics()
      diag.set_metric_entry("iosurface_id", sid)
      diag.set_metric_entry("iosurface_size", ssz)
      diag.set_metric_entry("iosurface_seed", sseed)
      Some(frame)
    }
    None => None
  }
}

///|
test "Design Studio macOS AppKit ServeFrameSource + UiHostDevtools loopback WS E2E" {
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

  let wm = @Fabric.WorkMeter::new(enabled=true)
  wm.record_layout_frame(rebuilt=true, repainted=true)
  let sf = @UiAppKitDevtools.AppKitServeFrameSource::new(surface)
  let iosurface_pub = @UiAppKit.AppKitIOSurfacePublisher::new()
  let agent = @devtools.UiHostDevtools::new(
    sess,
    app_id="design-studio",
    app_name="Design Studio",
    platform="macos",
    contract_fingerprint="fp-studio-macos",
    serve_frames=Some(sf),
    work_meter=Some(wm),
  )

  let _ = agent.step_frame(dt_ms=16.0)
  agent.sync_frame(1L)
  let io_frame = publish_iosurface_stats(iosurface_pub, surface, agent).unwrap()
  assert_true(io_frame.surface_id > 0U)
  assert_true(io_frame.pixel_width > 0 && io_frame.pixel_height > 0)
  let audit = agent.run_audit(highlight_first=false)
  assert_eq(audit.unseen_press_faults.length(), 0)
  assert_eq(audit.unnamed_press_faults.length(), 0)
  let parity = agent.check_layout_parity()
  assert_eq(parity.length(), 0)

  let film_rec : @HostTesting.FilmRecorder[Int32] = @HostTesting.FilmRecorder::new(
    sess,
  )
  let film_frame = agent.capture_film_step(
    film_rec,
    "gallery-macos",
    dt_ms=16.0,
  )
  assert_eq(film_frame.parity_diffs, 0)
  assert_eq(film_frame.unseen_press, 0)
  assert_eq(film_frame.unnamed_press, 0)

  let server = @devtools.WsDevtoolsServer::bind(agent, port=0).unwrap()
  let port = server.local_port()
  assert_true(port > 0)

  let client = @devtools.WsDevtoolsClient::connect(port~, path="/devtools").unwrap()
  let mut connected = false
  let mut spins = 0
  while !connected && spins < 500 {
    spins = spins + 1
    let _ = server.poll()
    connected = client.poll_connect().unwrap()
  }
  assert_true(connected)

  // 1) Hello
  let hello_payload = @rpc.schema_binary_encode_layout(
    @devtools.hello_request(),
    @rpc.SchemaBinaryValue::Rec([
      (691317607U, @rpc.SchemaBinaryValue::Int(1)),
      (
        1508557503U,
        @rpc.SchemaBinaryValue::Arr([@rpc.SchemaBinaryValue::Str("elements")]),
      ),
      (2139599045U, @rpc.SchemaBinaryValue::Str("fp-studio-macos")),
      (3088387913U, @rpc.SchemaBinaryValue::Str("studio-ws-test")),
    ]),
  ).unwrap()
  let hello_replies = studio_ws_call_until_exit(
    server, client, "s-1", "Hello", hello_payload,
  ).unwrap()
  assert_eq(hello_replies.length(), 1)

  // 2) WatchTrees
  let watch_payload = @rpc.schema_binary_encode_layout(
    @devtools.watch_trees_request(),
    @rpc.SchemaBinaryValue::Rec([
      (@devtools.native_fid("kind"), @rpc.SchemaBinaryValue::Str("layout")),
    ]),
  ).unwrap()
  let tree_replies = match
    studio_ws_call_until_exit(
      server, client, "s-2", "WatchTrees", watch_payload,
    ) {
    Ok(r) => r
    Err(e) => fail("WatchTrees failed: \{e}")
  }
  assert_true(tree_replies.length() >= 2)
  let mut total_tree_nodes = 0
  for r in tree_replies {
    if r is @rpc.RpcWireMessage::Chunk(_, cb) {
      match
        @rpc.schema_binary_decode_layout(
          @devtools.trees_watch_trees_chunk(),
          cb,
        ) {
        Ok(@rpc.SchemaBinaryValue::Arr(chunks)) =>
          for ch in chunks {
            if ch is @rpc.SchemaBinaryValue::Rec(pairs) {
              match
                @rpc.schema_binary_rec_get(pairs, @devtools.native_fid("nodes")) {
                Some(@rpc.SchemaBinaryValue::Arr(nodes)) =>
                  total_tree_nodes = total_tree_nodes + nodes.length()
                _ => ()
              }
            }
          }
        _ => ()
      }
    }
  }
  assert_true(total_tree_nodes > 1000)

  // 3) Capture -> real AppKit PNG bytes over loopback WebSocket
  let cap_payload = @rpc.schema_binary_encode_layout(
    @devtools.screenshot_request(),
    @rpc.SchemaBinaryValue::Rec([
      (@devtools.native_fid("format"), @rpc.SchemaBinaryValue::Str("png")),
      (@devtools.native_fid("chunkSize"), @rpc.SchemaBinaryValue::Int(65536)),
    ]),
  ).unwrap()
  let cap_replies = studio_ws_call_until_exit(
    server, client, "s-3", "Capture", cap_payload,
  ).unwrap()
  assert_true(cap_replies.length() >= 2)
  let png_buf : Array[Byte] = []
  for r in cap_replies {
    if r is @rpc.RpcWireMessage::Chunk(_, cb) {
      match
        @rpc.schema_binary_decode_layout(
          @devtools.screenshot_capture_chunk(),
          cb,
        ) {
        Ok(@rpc.SchemaBinaryValue::Arr(chunks)) =>
          for ch in chunks {
            if ch is @rpc.SchemaBinaryValue::Rec(cp) {
              match
                @rpc.schema_binary_rec_get(cp, @devtools.native_fid("bytes")) {
                Some(@rpc.SchemaBinaryValue::Bytes(bs)) =>
                  for b in bs {
                    png_buf.push(b)
                  }
                _ => ()
              }
            }
          }
        _ => ()
      }
    }
  }
  assert_true(png_buf.length() > 10000)
  // PNG magic signature: 0x89 'P' 'N' 'G'
  assert_eq(png_buf[0], b'\x89')
  assert_eq(png_buf[1], b'\x50')
  assert_eq(png_buf[2], b'\x4e')
  assert_eq(png_buf[3], b'\x47')

  // 4) Diagnostics(ExportMetrics) over WS
  let diag_payload = @rpc.schema_binary_encode_layout(
    @devtools.diagnostics_query_request(),
    @rpc.SchemaBinaryValue::Str("otlp"),
  ).unwrap()
  let diag_replies = studio_ws_call_until_exit(
    server, client, "s-4", "Diagnostics", diag_payload,
  ).unwrap()
  let mut diag_json = ""
  match diag_replies[0] {
    @rpc.RpcWireMessage::Exit(_, hole) =>
      match
        @rpc.schema_binary_decode_layout(
          @devtools.diagnostics_snapshot_exit(),
          hole,
        ) {
        Ok(@rpc.SchemaBinaryValue::ExitOk(@rpc.SchemaBinaryValue::Str(s))) =>
          diag_json = s
        _ => fail("expected ExitOk(Str) from Diagnostics over WS")
      }
    _ => fail("expected Exit message for Diagnostics")
  }
  assert_true(diag_json.contains("\"telemetry\":"))
  assert_true(diag_json.contains("\"workMeter\":"))
  assert_true(diag_json.contains("\"unseenPress\":0"))
  assert_true(diag_json.contains("\"unnamedPress\":0"))
  assert_true(diag_json.contains("\"parityDiffs\":0"))

  // 5) DevStats over WS carries live AppKit IOSurface id/size/seed
  let stats_replies = studio_ws_call_until_exit(
    server,
    client,
    "s-5",
    "DevStats",
    Bytes::make(0, b'\x00'),
  ).unwrap()
  let mut got_iosurface_id = ""
  let mut got_iosurface_size = ""
  let mut got_iosurface_seed = ""
  match stats_replies[0] {
    @rpc.RpcWireMessage::Exit(_, hole) =>
      match
        @rpc.schema_binary_decode_layout(@devtools.stats_dev_stats_exit(), hole) {
        Ok(@rpc.SchemaBinaryValue::ExitOk(@rpc.SchemaBinaryValue::Rec(pairs))) =>
          match
            @rpc.schema_binary_rec_get(pairs, @devtools.native_fid("entries")) {
            Some(@rpc.SchemaBinaryValue::Arr(entries)) =>
              for e in entries {
                if e is @rpc.SchemaBinaryValue::Rec(ep) {
                  let k = match
                    @rpc.schema_binary_rec_get(ep, @devtools.native_fid("key")) {
                    Some(@rpc.SchemaBinaryValue::Str(ks)) => ks
                    _ => ""
                  }
                  let v = match
                    @rpc.schema_binary_rec_get(
                      ep,
                      @devtools.native_fid("value"),
                    ) {
                    Some(@rpc.SchemaBinaryValue::Str(vs)) => vs
                    _ => ""
                  }
                  if k == "iosurface_id" {
                    got_iosurface_id = v
                  } else if k == "iosurface_size" {
                    got_iosurface_size = v
                  } else if k == "iosurface_seed" {
                    got_iosurface_seed = v
                  }
                }
              }
            _ => fail("expected entries in DevStats Exit")
          }
        _ => fail("expected ExitOk from DevStats")
      }
    _ => fail("expected Exit message for DevStats")
  }
  assert_eq(got_iosurface_id, io_frame.surface_id.to_string())
  assert_eq(
    got_iosurface_size,
    "\{io_frame.pixel_width}x\{io_frame.pixel_height}",
  )
  assert_true(got_iosurface_seed != "")

  println(
    "STUDIO_DEVTOOLS_WS_E2E: port=\{port} tree_nodes=\{total_tree_nodes} png_bytes=\{png_buf.length()} iosurface_id=\{io_frame.surface_id} iosurface_size=\{got_iosurface_size} parity_diffs=0 unseen_press=0 unnamed_press=0",
  )

  client.close()
  let _ = server.poll()
  server.close()
  iosurface_pub.dispose()
  agent.detach()
  root.dispose()
  surface.close()
}
