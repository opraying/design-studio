///|
/// Live DevTools WebSocket server integration for Design System Studio macOS
/// (`--devtools-ws <port>`, `--devtools-ws-host <host>`), backed by
/// `@devtools.DevtoolsWsHost` and `@UiAppKit.AppKitSurface::capture_frame_*`.

///|
priv struct AppKitServeFrameSource {
  inner : @devtools.FnServeFrameSource
}

///|
fn AppKitServeFrameSource::new(
  surface : @UiAppKit.AppKitSurface,
) -> AppKitServeFrameSource {
  {
    inner: @devtools.FnServeFrameSource::new(
      capture_rgba=fn() { surface.capture_frame_rgba() },
      capture_png=fn() { surface.capture_frame_png() },
    ),
  }
}

///|
impl @devtools.ServeFrameSource for AppKitServeFrameSource with fn present(self) {
  @devtools.ServeFrameSource::present(self.inner)
}

///|
impl @devtools.ServeFrameSource for AppKitServeFrameSource with fn capture(
  self,
  target,
  format,
) {
  @devtools.ServeFrameSource::capture(self.inner, target, format)
}

///|
priv struct LiveDesignStudioDevtools {
  host : @devtools.DevtoolsWsHost[Int32]
  iosurface_pub : @UiAppKit.AppKitIOSurfacePublisher
  work_meter : @Fabric.WorkMeter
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
  let host_res = @devtools.DevtoolsWsHost::start(
    session,
    host~,
    port~,
    app_id="dev.opraying.design-studio",
    app_name="Color System Studio",
    platform="macos",
    contract_fingerprint="fp-design-studio-macos",
    serve_frames=Some(sf),
    publish_surface=Some(fn(w, h, scale, rgba) {
      match iosurface_pub.publish_rgba8(w, h, rgba) {
        Some(sid) =>
          Some({
            surface_id: sid,
            pixel_width: w,
            pixel_height: h,
            scale,
            seed: iosurface_pub.seed(),
          })
        None => None
      }
    }),
    on_env_override=Some(fn(env) {
      on_env(env)
      true
    }),
    work_meter=Some(work_meter),
    announce=true,
    now_ms=now_ms(),
  )
  match host_res {
    Ok(ws_host) => {
      let agent = ws_host.agent()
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
      Ok({ host: ws_host, iosurface_pub, work_meter, })
    }
    Err(e) => {
      iosurface_pub.dispose()
      Err(e)
    }
  }
}

///|
fn LiveDesignStudioDevtools::bound_port(
  self : LiveDesignStudioDevtools,
) -> Int32 {
  self.host.bound_port()
}

///|
fn LiveDesignStudioDevtools::poll(self : LiveDesignStudioDevtools) -> Unit {
  ignore(self.host.poll(now_ms=now_ms()))
}

///|
fn LiveDesignStudioDevtools::on_flush(self : LiveDesignStudioDevtools) -> Unit {
  self.work_meter.begin_seg()
  self.work_meter.record_layout_frame(rebuilt=false, repainted=true)
  let _ = self.work_meter.end_seg()
  let _ = self.host.agent().step_frame(dt_ms=16.0)
  self.host.notify_frame(now_ms=now_ms())
}

///|
fn LiveDesignStudioDevtools::close(self : LiveDesignStudioDevtools) -> Unit {
  self.host.close()
  self.iosurface_pub.dispose()
}
