import { test } from "node:test"
import assert from "node:assert/strict"
import { lib } from "./load.mjs"
const W = lib("web")

test("bare domains get https://", () => {
  assert.equal(W.toUrl("github.com"), "https://github.com")
  assert.equal(W.toUrl("en.wikipedia.org/wiki/Rust"), "https://en.wikipedia.org/wiki/Rust")
  assert.equal(W.toUrl("GitHub.com"), "https://GitHub.com")
})
test("a scheme is kept", () => {
  assert.equal(W.toUrl("http://example.com/a?b=1"), "http://example.com/a?b=1")
  assert.equal(W.toUrl("https://x.dev"), "https://x.dev")
})
test("localhost and IPs, with ports", () => {
  assert.equal(W.toUrl("localhost:3000"), "http://localhost:3000")
  assert.equal(W.toUrl("192.168.1.1"), "http://192.168.1.1")
  assert.equal(W.toUrl("127.0.0.1:8080/x"), "http://127.0.0.1:8080/x")
})
test("search text is not a URL", () => {
  for (const t of ["", "rust traits", "node.js tutorial", "what is 2.5", "v1.2", "hello", "file.txt is", "a.b"])
    assert.equal(W.toUrl(t), "", t)
})
