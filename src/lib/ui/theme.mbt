///|
fn attrs_or_new(attrs : @html.Attrs?) -> @html.Attrs {
  match attrs {
    Some(attrs) => attrs.copy()
    None => @html.Attrs::build()
  }
}

///|
pub fn[C : @html.IsChildren] theme(
  style~ : Array[String] = [],
  children : C,
) -> @html.Html {
  @html.div(class="ui-theme", style~, children)
}
