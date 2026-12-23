///|
#external
pub type Node

///|
#external
pub type Event

///|
extern "js" fn is_null(node : Node) -> Bool =
  #| (node) => node == null

///|
fn optional(node : Node) -> Node? {
  if is_null(node) {
    None
  } else {
    Some(node)
  }
}

///|
extern "js" fn element_by_id_ffi(id : String) -> Node =
  #| (id) => document.getElementById(id)

///|
pub fn element_by_id(id : String) -> Node? {
  optional(element_by_id_ffi(id))
}

///|
pub extern "js" fn create_element(tag : String) -> Node =
  #| (tag) => document.createElement(tag)

///|
pub extern "js" fn create_text(text : String) -> Node =
  #| (text) => document.createTextNode(text)

///|
pub extern "js" fn Node::set_text(self : Node, text : String) -> Unit =
  #| (node, text) => { if (node.data !== text) node.data = text; }

///|
pub extern "js" fn Node::set_attribute(
  self : Node,
  name : String,
  value : String,
) -> Unit =
  #| (node, name, value) => node.setAttribute(name, value)

///|
pub extern "js" fn Node::remove_attribute(self : Node, name : String) -> Unit =
  #| (node, name) => node.removeAttribute(name)

///|
extern "js" fn Node::attribute_ffi(self : Node, name : String) -> String =
  #| (node, name) => node.getAttribute(name) ?? "\u0000"

///|
pub fn Node::attribute(self : Node, name : String) -> String? {
  match self.attribute_ffi(name) {
    "\u0000" => None
    value => Some(value)
  }
}

///|
pub extern "js" fn Node::value(self : Node) -> String =
  #| (node) => node.value

///|
pub extern "js" fn Node::set_value_keeping_caret(
  self : Node,
  value : String,
) -> Unit =
  #| (node, value) => { if (node.value !== value) node.value = value; }

///|
pub extern "js" fn Node::append_child(self : Node, child : Node) -> Unit =
  #| (node, child) => node.appendChild(child)

///|
pub extern "js" fn Node::insert_before(
  self : Node,
  child : Node,
  reference : Node,
) -> Unit =
  #| (node, child, reference) => node.insertBefore(child, reference)

///|
extern "js" fn Node::child_at_ffi(self : Node, index : Int32) -> Node =
  #| (node, index) => node.childNodes[index] ?? null

///|
pub fn Node::child_at(self : Node, index : Int32) -> Node? {
  optional(self.child_at_ffi(index))
}

///|
pub extern "js" fn Node::remove(self : Node) -> Unit =
  #| (node) => node.remove()

///|
pub extern "js" fn Node::remove_children(self : Node) -> Unit =
  #| (node) => node.replaceChildren()

///|
pub extern "js" fn Node::same(self : Node, other : Node) -> Bool =
  #| (node, other) => node === other

///|
pub extern "js" fn Node::set_handler(
  self : Node,
  name : String,
  handler : (Event) -> Unit,
) -> Unit =
  #| (node, name, handler) => {
  #|   const handlersWithoutPrototypeKeys = (node.__handlers ??= Object.create(null));
  #|   if (!Object.hasOwn(handlersWithoutPrototypeKeys, name)) {
  #|     node.addEventListener(name, (event) => handlersWithoutPrototypeKeys[name]?.(event));
  #|   }
  #|   handlersWithoutPrototypeKeys[name] = handler;
  #| }

///|
pub extern "js" fn Node::remove_handler(self : Node, name : String) -> Unit =
  #| (node, name) => { if (node.__handlers) node.__handlers[name] = undefined; }

///|
pub extern "js" fn Node::focus(self : Node) -> Unit =
  #| (node) => node.focus()

///|
pub extern "js" fn Node::click(self : Node) -> Unit =
  #| (node) => node.click()

///|
pub extern "js" fn Node::matches(self : Node, selector : String) -> Bool =
  #| (node, selector) => node.matches(selector)

///|
extern "js" fn Node::closest_ffi(self : Node, selector : String) -> Node =
  #| (node, selector) => node.closest?.(selector) ?? null

///|
pub fn Node::closest(self : Node, selector : String) -> Node? {
  optional(self.closest_ffi(selector))
}

///|
extern "js" fn Node::query_all_ffi(
  self : Node,
  selector : String,
) -> FixedArray[Node] =
  #| (node, selector) => Array.from(node.querySelectorAll(selector))

///|
pub fn Node::query_all(self : Node, selector : String) -> Array[Node] {
  Array::from_fixed_array(self.query_all_ffi(selector))
}

///|
pub extern "js" fn Node::show_popover(self : Node) -> Unit =
  #| (node) => node.showPopover()

///|
pub extern "js" fn Node::hide_popover(self : Node) -> Unit =
  #| (node) => node.hidePopover()

///|
pub extern "js" fn Node::show_dialog(self : Node, modal : Bool) -> Unit =
  #| (node, modal) => modal ? node.showModal() : node.show()

///|
pub extern "js" fn Node::close_dialog(self : Node) -> Unit =
  #| (node) => node.close()

///|
pub extern "js" fn Node::is_open(self : Node) -> Bool =
  #| (node) => node.open

///|
pub extern "js" fn Event::key(self : Event) -> String =
  #| (event) => event.key

///|
pub extern "js" fn Event::target(self : Event) -> Node =
  #| (event) => event.target

///|
pub extern "js" fn Event::is_on_backdrop_of(
  self : Event,
  dialog : Node,
) -> Bool =
  #| (event, dialog) => {
  #|   if (event.target !== dialog) return false;
  #|   const { left, right, top, bottom } = dialog.getBoundingClientRect();
  #|   return event.clientX < left || event.clientX > right || event.clientY < top || event.clientY > bottom;
  #| }

///|
pub extern "js" fn Event::prevent_default(self : Event) -> Unit =
  #| (event) => event.preventDefault()

///|
pub extern "js" fn request_animation_frame(f : () -> Unit) -> Unit =
  #| (f) => requestAnimationFrame(() => f())

///|
pub extern "js" fn Event::is_composing(self : Event) -> Bool =
  #| (event) => event.isComposing || event.keyCode === 229

///|
pub extern "js" fn Event::has_modifier(self : Event) -> Bool =
  #| (event) => event.ctrlKey || event.metaKey || event.altKey

///|
pub extern "js" fn Node::is_editable(self : Node) -> Bool =
  #| (node) => node.isContentEditable || ["INPUT", "TEXTAREA", "SELECT"].includes(node.tagName)

///|
pub extern "js" fn Node::scroll_into_view(self : Node, block : String) -> Unit =
  #| (node, block) => node.scrollIntoView({ block })

///|
pub extern "js" fn has_modal_dialog() -> Bool =
  #| () => document.querySelector("dialog:modal") != null

///|
pub extern "js" fn on_document_keydown(handler : (Event) -> Unit) -> Unit =
  #| (handler) => document.addEventListener("keydown", (event) => handler(event))
