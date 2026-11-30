///|
test "package_of" {
  inspect(package_of("src/lib/web/moon.pkg"), content="lib/web")
  inspect(package_of("src/core/chore.mbt"), content="core")
}

///|
test "imports keeps only the packages of this module" {
  let moon_pkg =
    #|import {
    #|  "internal/strawboar/core",
    #|  "moonbitlang/core/json",
    #|}
    #|
    #|import {
    #|  "internal/strawboar/lib/web",
    #|} for "test"
  assert_eq(imports(moon_pkg), ["core", "lib/web"])
}

///|
test "uses_ffi follows the imported packages" {
  let deps = {
    "core": ["lib/text"],
    "lib/text": ["lib/web"],
    "lib/web": [],
    "lib/pure": [],
  }
  let ffi_packages = Set::from_array(["lib/web"])
  assert_true(uses_ffi("lib/web", deps~, ffi_packages~))
  assert_true(uses_ffi("core", deps~, ffi_packages~))
  assert_false(uses_ffi("lib/pure", deps~, ffi_packages~))
}

///|
test "dependency_violations" {
  let ffi_packages = Set::from_array(["lib/web", "lib/cloudflare"])
  let violations = deps => {
    dependency_violations(deps, ffi_packages~).map(v => {
      v.split(":").next().unwrap().to_owned()
    })
  }
  assert_eq(
    violations({
      "core": ["core/schedule", "lib/pure"],
      "core/schedule": [],
      "app": ["core", "core/schedule", "lib/web"],
      "server": ["core", "lib/web", "lib/cloudflare"],
      "lib/cloudflare": ["lib/web"],
      "lib/pure": [],
      "lib/web": [],
    }),
    [],
  )
  assert_eq(
    violations({
      "core": ["lib/web", "lib/text", "app"],
      "core/schedule": ["lib/web"],
      "lib/text": ["lib/web"],
      "lib/web": [],
    }),
    [
      "core -> lib/web", "core -> lib/text", "core -> app", "core/schedule -> lib/web",
    ],
  )
  assert_eq(
    violations({
      "app": ["server", "lib/cloudflare", "lib/dom"],
      "lib/web": ["core"],
    }),
    [
      "app -> server", "app -> lib/cloudflare", "app -> lib/dom", "lib/web -> core",
    ],
  )
}

///|
test "assert_none fails with the reason and the violations" {
  assert_none([], reason="unused")
  let message = try assert_none(["a", "b"], reason="Rule") catch {
    Failure(message) => message
    _ => "other error"
  } noraise {
    _ => "no error"
  }
  assert_true(message.has_suffix("Rule:\na\nb"), msg=message)
}

///|
test "has_japanese ignores the symbols of the UI" {
  assert_false(has_japanese("✓ Done · 10/12 – 10/18 ⋮ ›"))
}

///|
test "has_japanese finds kanji, kana, ideographic punctuation and full-width forms, escaped to keep this file in English" {
  assert_true(has_japanese("Done: \u{6383}\u{9664}"))
  assert_true(has_japanese("\u{305D}"))
  assert_true(has_japanese("Done\u{3001}"))
  assert_true(has_japanese("\u{FF11}"))
}

///|
test "comment_lines counts the comment lines of each syntax" {
  let mbt =
    #|///|
    #|/// Doc
    #|fn f() -> Unit {
    #|  // inline
    #|  let url = "https://example.com"
    #|}
  inspect(comment_lines("src/a.mbt", mbt), content="2")
  inspect(
    comment_lines("src/a.mbtp", "// a\npredicate p() { true }"),
    content="1",
  )
  let ts =
    #|/**
    #| * Block
    #| */
    #|const a = 1; // trailing
    #|const url = "https://example.com // not a comment";
  inspect(comment_lines("a.ts", ts), content="4")
  inspect(comment_lines("index.html", "<!-- a\nb -->\n<p></p>"), content="2")
  inspect(comment_lines("db/seed.sql", "-- a\nSELECT 1;"), content="1")
  let hook =
    #|#!/bin/sh
    #|# a
    #|set -e
  inspect(comment_lines(".githooks/pre-commit", hook), content="1")
  inspect(
    comment_lines("ci.yaml", "# yaml-language-server: $schema=x\n# a"),
    content="1",
  )
  inspect(comment_lines("README.md", "# Title"), content="0")
}

///|
test "comment_violations lists the files with comments" {
  assert_eq(comment_violations([("a.mbt", 2), ("b.mbt", 0)]), [
    "a.mbt: 2 comment lines",
  ])
}

///|
test "applied migrations are exempt from the comment rule" {
  assert_true(is_comment_exempt("db/migrations/0001_create_chores.sql"))
  assert_false(is_comment_exempt("db/seed.sql"))
}
