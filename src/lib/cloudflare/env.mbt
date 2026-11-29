///|
#external
pub type Env

///|
pub extern "js" fn Env::string_var(self : Env, name : String) -> String =
  #| (env, name) => typeof env[name] === "string" ? env[name] : ""

///|
pub extern "js" fn Env::d1(self : Env, name : String) -> D1Database =
  #| (env, name) => env[name]
