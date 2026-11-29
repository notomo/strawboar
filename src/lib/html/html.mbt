///|
struct Element {
  tag : String
  key : String?
  attrs : Array[(String, String)]
  value : String?
  handlers : Array[(String, (@dom.Event) -> Unit)]
  children : Array[Html]
}

///|
pub enum Html {
  Element(Element)
  Text(String)
  Fragment(Array[Html])
}

///|
pub let nothing : Html = Fragment([])

///|
pub fn text(text : String) -> Html {
  Text(text)
}

///|
pub fn fragment(children : Array[Html]) -> Html {
  Fragment(children)
}

///|
pub(open) trait IsChildren {
  fn to_children(Self) -> Array[Html]
}

///|
pub impl IsChildren for String with fn to_children(self) {
  [Text(self)]
}

///|
pub impl IsChildren for Html with fn to_children(self) {
  [self]
}

///|
pub extend Html with IsChildren::{to_children}

///|
pub impl IsChildren for Array[Html] with fn to_children(self) {
  self
}

///|
pub impl IsChildren for Map[String, Html] with fn to_children(self) {
  self
  .iter()
  .map(entry => {
    let (key, html) = entry
    match html {
      Element(element) => Element({ ..element, key: Some(key), })
      html => html
    }
  })
  .collect()
}
