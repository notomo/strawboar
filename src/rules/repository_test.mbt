///|
test "packages depend only on the packages they are allowed to" {
  @rules.assert_none(
    @rules.dependency_violations(
      @rules.read_packages(),
      ffi_packages=@rules.read_ffi_packages(),
    ),
    reason="Forbidden package dependencies",
  )
}

///|
test "raw JS FFI lives only in lib" {
  @rules.assert_none(
    @rules.files_containing("src", suffix=".mbt", @rules.ffi).filter(path => {
      !path.has_prefix("src/lib/")
    }),
    reason="Raw JS FFI goes to src/lib (web or cloudflare), so that the other packages stay pure",
  )
}

///|
test "e2e specs use the page object for locators" {
  let violations = [".locator(", ".getBy"].map(needle => {
    @rules.files_containing("e2e", suffix=".spec.ts", needle)
  })
  @rules.assert_none(
    violations.fold(init=[], (all, more) => all + more),
    reason="Keep locators and UI actions in the page object of e2e/page.ts",
  )
}

///|
test "the repository is written in English" {
  @rules.assert_none(
    @rules.read_text_files().filter_map(file => {
      let (path, text) = file
      if @rules.has_japanese(text) {
        Some(path)
      } else {
        None
      }
    }),
    reason="This is a public repository, so everything in it (UI text included) is in English",
  )
}

///|
test "the commit-msg hook finds the same Japanese characters as the rule" {
  let hook = @fs.read_file_to_string(".githooks/commit-msg")
  assert_true(
    hook.contains("const ranges = \{@rules.japanese_ranges_js()};"),
    msg="Make the ranges of .githooks/commit-msg the same as @rules.japanese_ranges",
  )
}

///|
test "lib/html takes no attribute or event name from outside" {
  let mbti = @fs.read_file_to_string("src/lib/html/pkg.generated.mbti")
  @rules.assert_none(
    ["Attrs::attr(", "Attrs::flag(", "Attrs::on("].filter(name => {
      mbti.contains("fn \{name}")
    }),
    reason="An attribute name from outside could be an event handler (onclick) or a URL (href) taking user data, so add a helper with a fixed name instead",
  )
}

///|
test "the repository has no comments" {
  @rules.assert_none(
    @rules.comment_violations(@rules.read_comment_counts()),
    reason="No comments: put the reason in a name, a type, a test or AGENTS.md instead",
  )
}

///|
test "the Worker has no preview URLs" {
  let config = @fs.read_file_to_string("cloudflare.config.ts")
  assert_true(
    config.contains("previewUrls: false,"),
    msg="A preview URL per version would easily be left outside of Cloudflare Access",
  )
}

///|
test "the manifest is fetched with cookies" {
  let html = @fs.read_file_to_string("index.html")
  assert_true(
    html.contains(
      "<link rel=\"manifest\" href=\"/manifest.webmanifest\" crossorigin=\"use-credentials\" />",
    ),
    msg="Cloudflare Access protects every path, so the manifest is only served with its cookie",
  )
}
