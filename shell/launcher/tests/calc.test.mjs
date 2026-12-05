import { test } from "node:test"
import assert from "node:assert/strict"
import { lib } from "./load.mjs"
const C = lib("calc")

for (const s of ["12*4", "2^10", "(2+3)*4", "sqrt(16)+1", "5 km to mi", "100 usd to eur", "72 f in c", "50%", "3.5 / 7"])
  test(`maths: ${s}`, () => assert.equal(C.looksLikeMath(s), true))
for (const s of ["hello world", "firefox", "42", "notes-2", "C++ 20", "v1.2", "", "1", "kitty 2"])
  test(`not maths: ${JSON.stringify(s)}`, () => assert.equal(C.looksLikeMath(s), false))

test("cleanResult keeps the first line", () => assert.equal(C.cleanResult("48\n", "12*4"), "48"))
test("cleanResult drops empty, errors and echoes", () => {
  assert.equal(C.cleanResult("", "1+"), null)
  assert.equal(C.cleanResult("error: bad", "1+"), null)
  assert.equal(C.cleanResult("4 2", "42"), null)
})
test("cleanResult turns qalc's Unicode minus into a plain hyphen", () =>
  assert.equal(C.cleanResult("−12\n", "-3*4"), "-12"))
