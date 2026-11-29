///|
pub extern "js" fn reload() -> Unit =
  #| () => location.reload()

///|
pub extern "js" fn navigate(url : String) -> Unit =
  #| (url) => location.assign(url)
