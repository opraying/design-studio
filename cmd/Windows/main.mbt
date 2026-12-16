///|
/// Native Windows (WinUI 3) entry point for Design System Studio (`UiWinUI3` + `UiKit`).

///|
fn main {
  let win_holder : Ref[@Microsoft_UI_Xaml.IWindow?] = { val: None, }
  let surf_holder : Ref[@UiWinUI3.WinUI3Surface?] = { val: None, }
  let keep_alive : Array[() -> Unit] = []

  @Microsoft_UI_Xaml.run_application(fn(_app) {
    try {
      let win_raw = @Roapi.ro_activate_instance("Microsoft.UI.Xaml.Window")
      let win = @Microsoft_UI_Xaml.IWindow::query(win_raw)
      win.set_title("Design Studio")
      let hub = @UiNative.DeviceHub::new()
      let design_hub = @UiNative.DesignHub::new()
      let (surface, root) = @UiWinUI3.mount_window(
        win,
        @StudioApp.studio_app(hub, design_hub~),
        (),
        width=1440.0,
        height=900.0,
        device_hub=hub,
        design_hub~,
        setup_session=fn(surf, sess) {
          @HostWinUI3.register_canvas_view(surf, sess)
        },
      )
      let canvas_cache = @StudioApp.CanvasSyncCache::new()
      @StudioApp.sync_studio_canvases(
        root.session(),
        root.model(),
        canvas_cache,
      )
      let canvas_unsub = root
        .session()
        .add_after_flush_hook(fn() {
          @StudioApp.sync_studio_canvases(
            root.session(),
            root.model(),
            canvas_cache,
          )
        })
      keep_alive.push(fn() {
        ignore(canvas_unsub)
        root.relayout()
      })
      win_holder.val = Some(win)
      surf_holder.val = Some(surface)
      win.activate()
    } catch {
      err => abort("Design Studio WinUI 3 failed: \{err}")
    }
  })
}
