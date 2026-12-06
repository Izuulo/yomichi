// Loads a QML JavaScript library (".pragma library" + ".import" lines) into a node vm context,
// so lib/*.js can be unit-tested without Qt. Returns the context: its top-level functions are the API.
import fs from "node:fs"
import path from "node:path"
import vm from "node:vm"

const cache = new Map()

export function load(file) {
  const abs = path.resolve(file)
  if (cache.has(abs)) return cache.get(abs)
  const ctx = {}
  let src = fs.readFileSync(abs, "utf8")
  src = src.replace(/^\.pragma library\s*$/m, "")
  src = src.replace(/^\.import "(.+?)" as (\w+)\s*$/gm, (_, dep, name) => {
    ctx[name] = load(path.join(path.dirname(abs), dep))
    return ""
  })
  vm.createContext(ctx)
  vm.runInContext(src, ctx, { filename: abs })
  cache.set(abs, ctx)
  return ctx
}

// vm objects have another realm's prototypes; deepStrictEqual needs plain copies
export const plain = x => JSON.parse(JSON.stringify(x))

export const lib = name => load(new URL(`../lib/${name}.js`, import.meta.url).pathname)
