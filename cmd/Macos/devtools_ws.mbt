///|
/// Live DevTools WebSocket server integration for Design System Studio macOS
/// (`--devtools-ws <port>`, `--devtools-ws-host <host>`), backed by
/// `@UiAppKitDevtools::start_appkit_devtools` and `@UiNativeDevtools`.

///|
priv struct LiveDesignStudioDevtools {
  inner : @UiNativeDevtools.UiNativeDevtools[Int32]
}

///|
fn LiveDesignStudioDevtools::start(
  surface : @UiAppKit.AppKitSurface,
  root : @UiNativeReconciler.MountedNativeRoot[
    Int32,
    @StudioApp.StudioModel,
    @StudioApp.StudioMsg,
  ],
  port : Int32,
  host~ : String = "0.0.0.0",
  on_env~ : (@devtools.DevtoolsEnvState) -> Unit = fn(_) { () },
) -> Result[LiveDesignStudioDevtools, String] {
  match
    @UiAppKitDevtools.start_appkit_devtools(
      surface,
      root,
      host~,
      port~,
      app_id="dev.opraying.design-studio",
      app_name="Color System Studio",
      contract_fingerprint="fp-design-studio-macos",
      on_env_override=Some(fn(env) {
        on_env(env)
        true
      }),
      announce=true,
      now_ms=now_ms(),
    ) {
    Ok(dt) => {
      let agent = dt.agent()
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
      ignore(agent.step_frame(dt_ms=16.0))
      Ok({ inner: dt, })
    }
    Err(e) => Err(e)
  }
}

///|
fn LiveDesignStudioDevtools::bound_port(
  self : LiveDesignStudioDevtools,
) -> Int32 {
  self.inner.bound_port()
}

///|
fn LiveDesignStudioDevtools::poll(self : LiveDesignStudioDevtools) -> Unit {
  ignore(self.inner.poll(now_ms=now_ms()))
}

///|
fn LiveDesignStudioDevtools::on_flush(self : LiveDesignStudioDevtools) -> Unit {
  self.inner.on_flush(now_ms=now_ms())
}

///|
fn LiveDesignStudioDevtools::close(self : LiveDesignStudioDevtools) -> Unit {
  self.inner.close()
}
