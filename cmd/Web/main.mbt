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
  let design_hub = @UiNative.DesignHub::new()
  @StudioApp.set_studio_clock(js_now)
  let (surface, root) = @UiNativeDom.mount_css_native(
    doc,
    container,
    @StudioApp.studio_app(hub, design_hub~),
    (),
    device_hub=hub,
    setup_session=fn(surf, sess) {
      @UiNativeDom.register_canvas_view(surf, sess)
    },
  )
  let seen_dark : Ref[Bool?] = Ref(None)
  let sync_dark = fn(dark : Bool) {
    if seen_dark.val != Some(dark) {
      seen_dark.val = Some(dark)
      surface.set_dark_mode(dark)
    }
  }
  sync_dark(root.model().config.is_dark)
  let canvas_cache = @StudioApp.CanvasSyncCache::new()
  @StudioApp.sync_studio_canvases(root.session(), root.model(), canvas_cache)
  // Live "TailwindSheet: N rules · X KB": compile the mounted class lists +
  // active skin's UiKit parts into `<style id="design-studio-sheet">`, now and
  // whenever classes or skin/theme change.
  let seen_lists = Ref(-1)
  let seen_chars = Ref(-1)
  let seen_snap = [root.model().snapshot]
  let syncing_sheet = Ref(false)
  let publish = fn() {
    if syncing_sheet.val {
      return
    }
    syncing_sheet.val = true
    let model = root.model()
    sync_dark(model.config.is_dark)
    let lists = root.class_lists()
    let mut chars = 0
    for c in lists {
      chars += c.length()
    }
    if lists.length() == seen_lists.val &&
      chars == seen_chars.val &&
      physical_equal(model.snapshot, seen_snap[0]) {
      syncing_sheet.val = false
      return
    }
    seen_lists.val = lists.length()
    seen_chars.val = chars
    seen_snap[0] = model.snapshot
    let t0 = js_now()
    let design = model.snapshot.design
    let sheet = @Tailwind.TailwindSheet::new(design~)
    for k in @UiKitSkinCore.required_part_keys() {
      sheet.add_classes(@UiKitSkinCore.part_class(design, k))
    }
    for c in lists {
      sheet.add_classes(c)
    }
    let css = sheet.to_css(include_theme_vars=true)
    upsert_style_tag_js(doc.as_any(), "design-studio-sheet", css)
    root.send(
      @StudioApp.SetSheetStats(sheet.rule_count(), css.length(), js_now() - t0),
    )
    syncing_sheet.val = false
  }
  ignore(
    root
    .session()
    .add_after_flush_hook(fn() {
      sync_dark(root.model().config.is_dark)
      @StudioApp.sync_studio_canvases(
        root.session(),
        root.model(),
        canvas_cache,
      )
      publish()
    }),
  )
  publish()
  js_set_interval(publish, 750)
}

///|
extern "js" fn upsert_style_tag_js(
  doc : @JsRuntime.Any,
  id : String,
  css : String,
) -> Unit =
  #|(doc, id, css) => {
  #|  let el = doc.getElementById(id);
  #|  if (!el) {
  #|    el = doc.createElement("style");
  #|    el.setAttribute("id", id);
  #|    (doc.head || doc.documentElement).appendChild(el);
  #|  }
  #|  if (el.textContent !== css) el.textContent = css;
  #|}

///|
extern "js" fn js_now() -> Double =
  #|() => performance.now()

///|
extern "js" fn js_set_interval(f : () -> Unit, ms : Int32) -> Unit =
  #|(f, ms) => { setInterval(f, ms); }
