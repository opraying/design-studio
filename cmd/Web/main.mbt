///|
/// Web Browser DOM entrypoint for Design System Studio (`UiNativeDom` + `UiKit`).

///|
fn main {
  let doc_any = @JsRuntime.global_this().get_prop("document")
  if !@JsRuntime.is_object(doc_any) {
    return
  }
  let doc : @Dom.Document = @JsRuntime.from_any(doc_any)
  let container_opt = doc.get_element_by_id("app") catch { _ => None }
  let container = match container_opt {
    Some(el) => el
    None => {
      let body_any = doc.as_any().get_prop("body")
      if @JsRuntime.is_object(body_any) {
        let body : @Dom.Element = @JsRuntime.from_any(body_any)
        body
      } else {
        return
      }
    }
  }
  let hub = @UiNative.DeviceHub::new()
  @StudioApp.set_studio_clock(js_now)
  let (_surface, root) = @UiNativeDom.mount(
    doc,
    container,
    @StudioApp.studio_app(hub),
    (),
    device_hub=hub,
    setup_session=fn(surf, sess) {
      @UiNativeDom.register_canvas_view(surf, sess)
    },
  )
  let canvas_cache = @StudioApp.CanvasSyncCache::new()
  @StudioApp.sync_studio_canvases(root.session(), root.model(), canvas_cache)
  ignore(
    root
    .session()
    .add_after_flush_hook(fn() {
      @StudioApp.sync_studio_canvases(
        root.session(),
        root.model(),
        canvas_cache,
      )
    }),
  )
  // Live "TailwindSheet: N rules · X KB": compile the mounted class lists, now
  // and whenever they (or the theme) change.
  let seen_lists = Ref(-1)
  let seen_chars = Ref(-1)
  let seen_snap = [root.model().snapshot]
  let publish = fn() {
    let model = root.model()
    let lists = root.class_lists()
    let mut chars = 0
    for c in lists {
      chars += c.length()
    }
    if lists.length() == seen_lists.val &&
      chars == seen_chars.val &&
      physical_equal(model.snapshot, seen_snap[0]) {
      return
    }
    seen_lists.val = lists.length()
    seen_chars.val = chars
    seen_snap[0] = model.snapshot
    let t0 = js_now()
    let sheet = @Tailwind.TailwindSheet::new(design=model.snapshot.design)
    for c in lists {
      sheet.add_classes(c)
    }
    let css = sheet.to_css()
    root.send(
      @StudioApp.SetSheetStats(sheet.rule_count(), css.length(), js_now() - t0),
    )
  }
  publish()
  js_set_interval(publish, 750)
}

///|
extern "js" fn js_now() -> Double =
  #|() => performance.now()

///|
extern "js" fn js_set_interval(f : () -> Unit, ms : Int32) -> Unit =
  #|(f, ms) => { setInterval(f, ms); }
