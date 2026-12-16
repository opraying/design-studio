///|
/// Native Linux (GTK 4) entry point for Design System Studio (`UiGtk` + `UiKit`).

///|
fn main {
  @Gtk.run_app("com.opraying.designstudio", on_activate=fn(app) {
    let win = @Gtk.ApplicationWindow::new(app)
    win.set_title("Design Studio")
    win.set_default_size(1440, 900)
    let hub = @UiNative.DeviceHub::new()
    let design_hub = @UiNative.DesignHub::new()
    let (surface, root) = @UiGtk.mount_window(
      win.as_gtk_window(),
      @StudioApp.studio_app(hub, design_hub~),
      (),
      device_hub=hub,
      design_hub~,
      setup_session=fn(surf, sess) { @HostGtk.register_canvas_view(surf, sess) },
    )
    let canvas_cache = @StudioApp.CanvasSyncCache::new()
    @StudioApp.sync_studio_canvases(root.session(), root.model(), canvas_cache)
    let canvas_unsub = root
      .session()
      .add_after_flush_hook(fn() {
        @StudioApp.sync_studio_canvases(
          root.session(),
          root.model(),
          canvas_cache,
        )
      })
    let close_sub = win
      .as_gtk_window()
      .on_close_request(fn(_) {
        ignore(canvas_unsub)
        root.dispose()
        surface.close()
        false
      })
    ignore(close_sub)
    win.present()
  })
}
