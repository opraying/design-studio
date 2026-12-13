///|
/// Live DevTools WebSocket server integration for Design System Studio macOS
/// (`--devtools-ws <port>`, `--devtools-ws-host <host>`), sharing `AppKitServeFrameSource` with `macos` tests.

///|

///|
priv struct AppKitServeFrameSource {
  surface : @UiAppKit.AppKitSurface
  mut seq : UInt64
  mut cached_seq : UInt64
  mut cached_rep : @AppKit.NSBitmapImageRep?
  mut cached_px_w : Int32
  mut cached_px_h : Int32
  mut cached_scale : Double
  mut cached_rgba : Bytes?
  mut cached_png : Bytes?
}

///|
fn AppKitServeFrameSource::new(
  surface : @UiAppKit.AppKitSurface,
) -> AppKitServeFrameSource {
  {
    surface,
    seq: 0UL,
    cached_seq: 0UL,
    cached_rep: None,
    cached_px_w: 0,
    cached_px_h: 0,
    cached_scale: 1.0,
    cached_rgba: None,
    cached_png: None,
  }
}

///|
impl @devtools.ServeFrameSource for AppKitServeFrameSource with fn present(self) {
  self.seq = self.seq + 1UL
  self.cached_seq = 0UL
  self.cached_rep = None
  self.cached_rgba = None
  self.cached_png = None
  self.seq
}

///|
fn AppKitServeFrameSource::ensure_bitmap(
  self : AppKitServeFrameSource,
) -> Result[(@AppKit.NSBitmapImageRep, UInt64, Int32, Int32, Double), String] {
  let seq = if self.seq == 0UL { 1UL } else { self.seq }
  if self.cached_seq == seq {
    match self.cached_rep {
      Some(rep) =>
        return Ok(
          (rep, seq, self.cached_px_w, self.cached_px_h, self.cached_scale),
        )
      None => ()
    }
  }
  let content = if self.surface.is_headless() {
    self.surface.root_nsview()
  } else {
    match self.surface.window().content_view() {
      Some(cv) => cv
      None => self.surface.root_nsview()
    }
  }
  content.layout_subtree_if_needed()
  let bounds = content.bounds()
  if bounds.size.width <= 0.0 || bounds.size.height <= 0.0 {
    return Err("empty AppKit content bounds")
  }
  guard content.bitmap_image_rep_for_caching_display_in_rect(bounds)
    is Some(rep) else {
    return Err("bitmap_image_rep_for_caching_display_in_rect failed")
  }
  content.cache_display_in_rect(bounds, to_bitmap_image_rep=rep)
  let img_rep = rep.as_nsimagerep()
  let pw = img_rep.pixels_wide().to_int()
  let ph = img_rep.pixels_high().to_int()
  let px_w = if pw > 0 { pw } else { bounds.size.width.to_int().max(1) }
  let px_h = if ph > 0 { ph } else { bounds.size.height.to_int().max(1) }
  let scale = if bounds.size.width > 0.0 {
    (px_w.to_double() / bounds.size.width).max(1.0)
  } else {
    1.0
  }
  self.cached_seq = seq
  self.cached_rep = Some(rep)
  self.cached_px_w = px_w
  self.cached_px_h = px_h
  self.cached_scale = scale
  self.cached_rgba = None
  self.cached_png = None
  Ok((rep, seq, px_w, px_h, scale))
}

///|
fn AppKitServeFrameSource::ensure_rgba(
  self : AppKitServeFrameSource,
) -> Result[(UInt64, Int32, Int32, Double, Bytes), String] {
  let (rep, seq, px_w, px_h, scale) = match self.ensure_bitmap() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  if self.cached_seq == seq {
    match self.cached_rgba {
      Some(rgba) => return Ok((seq, px_w, px_h, scale, rgba))
      None => ()
    }
  }
  match rep.to_rgba_bytes() {
    Some((rw, rh, rgba)) => {
      self.cached_px_w = rw
      self.cached_px_h = rh
      self.cached_rgba = Some(rgba)
      Ok((seq, rw, rh, scale, rgba))
    }
    None => Err("to_rgba_bytes failed")
  }
}

///|
impl @devtools.ServeFrameSource for AppKitServeFrameSource with fn capture(
  self,
  _target,
  format,
) {
  if format == "rgba" {
    match self.ensure_rgba() {
      Ok((seq, px_w, px_h, scale, rgba)) =>
        Ok({
          seq,
          width: px_w,
          height: px_h,
          scale,
          format: "rgba",
          bytes: rgba,
        })
      Err(e) => Err(e)
    }
  } else {
    let (rep, seq, px_w, px_h, scale) = match self.ensure_bitmap() {
      Ok(v) => v
      Err(e) => return Err(e)
    }
    if self.cached_seq == seq {
      match self.cached_png {
        Some(bytes) =>
          return Ok({
            seq,
            width: px_w,
            height: px_h,
            scale,
            format: "png",
            bytes,
          })
        None => ()
      }
    }
    guard rep.representation_using_type(
        @AppKit.NSBitmapImageFileType::png(),
        properties=@Foundation.NSDictionary::new(),
      )
      is Some(png_data) else {
      return Err("png representation failed")
    }
    let bytes = png_data.to_bytes()
    self.cached_png = Some(bytes)
    Ok({ seq, width: px_w, height: px_h, scale, format: "png", bytes, })
  }
}

///|
priv struct LiveDesignStudioDevtools {
  surface : @UiAppKit.AppKitSurface
  sf : AppKitServeFrameSource
  iosurface_pub : @UiAppKit.AppKitIOSurfacePublisher
  agent : @devtools.UiHostDevtools[Int32]
  server : @devtools.WsDevtoolsServer[Int32]
  announcer : @devtools.DiscoveryAnnouncer?
  work_meter : @Fabric.WorkMeter
  mut frame_seq : Int64
  mut last_publish_ms : Double
  mut dirty_iosurface : Bool
  scroll_dirty : Ref[Bool]
  env_dirty : Ref[Bool]
  mut pending_broadcast : Bool
  event_sink_unsub : () -> Unit
}

///|
fn publish_iosurface_frame_stats(
  iosurface_pub : @UiAppKit.AppKitIOSurfacePublisher,
  agent : @devtools.UiHostDevtools[Int32],
  px_w : Int32,
  px_h : Int32,
  scale : Double,
  rgba : Bytes,
) -> @UiAppKit.AppKitIOSurfaceFrame? {
  guard iosurface_pub.publish_rgba8(px_w, px_h, rgba) is Some(sid) else {
    return None
  }
  let frame : @UiAppKit.AppKitIOSurfaceFrame = {
    surface_id: sid,
    pixel_width: px_w,
    pixel_height: px_h,
    scale,
    seed: iosurface_pub.seed(),
  }
  let s_id = frame.surface_id.to_string()
  let ssz = "\{frame.pixel_width}x\{frame.pixel_height}"
  let sseed = frame.seed.to_string()
  @devtools.protocol_stats_set_entry("iosurface_id", s_id)
  @devtools.protocol_stats_set_entry("iosurface_size", ssz)
  @devtools.protocol_stats_set_entry("iosurface_seed", sseed)
  let diag = agent.diagnostics()
  diag.set_metric_entry("iosurface_id", s_id)
  diag.set_metric_entry("iosurface_size", ssz)
  diag.set_metric_entry("iosurface_seed", sseed)
  Some(frame)
}

///|
fn publish_iosurface_stats_cached(
  iosurface_pub : @UiAppKit.AppKitIOSurfacePublisher,
  sf : AppKitServeFrameSource,
  agent : @devtools.UiHostDevtools[Int32],
) -> @UiAppKit.AppKitIOSurfaceFrame? {
  match sf.ensure_rgba() {
    Ok((_, px_w, px_h, scale, rgba)) =>
      publish_iosurface_frame_stats(
        iosurface_pub, agent, px_w, px_h, scale, rgba,
      )
    Err(_) => None
  }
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
fn LiveDesignStudioDevtools::start(
  surface : @UiAppKit.AppKitSurface,
  session : @UiHost.UiHostSession[Int32],
  port : Int32,
  host~ : String = "0.0.0.0",
  on_env~ : (@devtools.DevtoolsEnvState) -> Unit = fn(_) { () },
) -> Result[LiveDesignStudioDevtools, String] {
  let work_meter = @Fabric.WorkMeter::new(enabled=true)
  work_meter.begin_seg()
  work_meter.record_layout_frame(rebuilt=true, repainted=true)
  let _ = work_meter.end_seg()

  let sf = AppKitServeFrameSource::new(surface)
  let iosurface_pub = @UiAppKit.AppKitIOSurfacePublisher::new()
  let agent = @devtools.UiHostDevtools::new(
    session,
    app_id="dev.opraying.design-studio",
    app_name="Color System Studio",
    platform="macos",
    contract_fingerprint="fp-design-studio-macos",
    serve_frames=Some(sf),
    work_meter=Some(work_meter),
  )

  let diag = agent.diagnostics()
  diag.set_metric_entry("studio.preset", "material-tonal")
  diag.set_metric_entry("token", "ds_probe_live_token_secret")
  diag.record_journal_entry("studio.startup", "appkit-window-mounted")
  diag.record_journal_entry("password", "ds_probe_live_password_secret")
  diag.set_config_entry("studio.theme", "apple_hig")
  diag.set_config_entry("api_key", "ds_probe_live_api_key_secret")
  diag.set_config_entry("authorization", "Bearer ds_probe_live_jwt_secret")

  match surface.node_by_testid("inspector-sidebar") {
    Some(nid) =>
      agent.set_node_attrs(nid, [
        ("studio.role", "inspector-sidebar"),
        ("api_key", "ds_probe_node_api_key_secret"),
      ])
    None => ()
  }

  let _ = agent.step_frame(dt_ms=16.0)
  agent.sync_frame(1L)
  let _ = publish_iosurface_stats_cached(iosurface_pub, sf, agent)

  let scroll_dirty_flag = Ref(false)
  let event_sink_unsub = session.add_global_event_sink(fn(_nid, ev) {
    match ev {
      Scroll(_, _) => scroll_dirty_flag.val = true
      _ => ()
    }
  })

  match @devtools.WsDevtoolsServer::bind(agent, host~, port~) {
    Ok(server) => {
      let dirty_on_env = Ref(false)
      agent.set_env_override_handler(
        Some(fn(env) {
          on_env(env)
          dirty_on_env.val = true
          true
        }),
      )
      let announcer = match
        @devtools.DiscoveryAnnouncer::start(
          name="dev.opraying.design-studio",
          title="Color System Studio",
          service_port=server.local_port(),
          platform="macos",
          ws_path="/devtools?push=1&topics=frame,tree,env&credits=6",
          supports_push=true,
        ) {
        Ok(a) => {
          ignore(a.tick(now_ms(), force=true))
          Some(a)
        }
        Err(_) => None
      }
      Ok({
        surface,
        sf,
        iosurface_pub,
        agent,
        server,
        announcer,
        work_meter,
        frame_seq: 1L,
        last_publish_ms: now_ms(),
        dirty_iosurface: false,
        scroll_dirty: scroll_dirty_flag,
        env_dirty: dirty_on_env,
        pending_broadcast: false,
        event_sink_unsub: fn() {
          scroll_dirty_flag.val = false
          dirty_on_env.val = false
          event_sink_unsub()
        },
      })
    }
    Err(e) => {
      event_sink_unsub()
      iosurface_pub.dispose()
      agent.detach()
      Err(e)
    }
  }
}

///|
fn LiveDesignStudioDevtools::bound_port(
  self : LiveDesignStudioDevtools,
) -> Int32 {
  self.server.local_port()
}

///|
fn LiveDesignStudioDevtools::publish_iosurface(
  self : LiveDesignStudioDevtools,
  force~ : Bool = false,
) -> Unit {
  if !force && !self.dirty_iosurface {
    return
  }
  let t = now_ms()
  if !force && t - self.last_publish_ms < 200.0 {
    return
  }
  self.last_publish_ms = t
  self.dirty_iosurface = false
  let _ = publish_iosurface_stats_cached(
    self.iosurface_pub,
    self.sf,
    self.agent,
  )
  self.pending_broadcast = true
}

///|
fn LiveDesignStudioDevtools::poll(self : LiveDesignStudioDevtools) -> Unit {
  ignore(self.server.poll())
  match self.announcer {
    Some(a) => ignore(a.tick(now_ms()))
    None => ()
  }
  if self.server.client_count() == 0 {
    return
  }
  if self.scroll_dirty.val {
    self.scroll_dirty.val = false
    self.frame_seq = self.frame_seq + 1L
    self.agent.sync_frame(self.frame_seq)
    self.dirty_iosurface = true
    self.pending_broadcast = true
  }
  if self.env_dirty.val {
    self.env_dirty.val = false
    self.frame_seq = self.frame_seq + 1L
    self.agent.sync_frame(self.frame_seq)
    self.dirty_iosurface = true
    self.pending_broadcast = true
  }
  if self.dirty_iosurface {
    self.publish_iosurface(force=false)
  }
  if self.pending_broadcast {
    ignore(self.server.broadcast_frame_invalidated(reason="flush"))
    self.pending_broadcast = false
  }
}

///|
fn LiveDesignStudioDevtools::on_flush(self : LiveDesignStudioDevtools) -> Unit {
  self.frame_seq = self.frame_seq + 1L
  self.work_meter.begin_seg()
  self.work_meter.record_layout_frame(rebuilt=false, repainted=true)
  let _ = self.work_meter.end_seg()
  let _ = self.agent.step_frame(dt_ms=16.0)
  self.agent.sync_frame(self.frame_seq)
  self.dirty_iosurface = true
  self.pending_broadcast = true
}

///|
fn LiveDesignStudioDevtools::close(self : LiveDesignStudioDevtools) -> Unit {
  (self.event_sink_unsub)()
  match self.announcer {
    Some(a) => a.close()
    None => ()
  }
  self.server.close()
  self.iosurface_pub.dispose()
  self.agent.detach()
}
