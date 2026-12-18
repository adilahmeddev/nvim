local W = require "refactoring.workspace"
local S = require "refactoring.signature"
local Z = require "refactoring.zig"
local samples = {
  rust = "fn sum(x: i32, y: i32) -> i32 { x+y }",
  zig = "fn sum(x: i32, y: i32) i32 { return x+y; }",
  go = "package p\nfunc sum(x int, y int) int { return x+y }",
  kotlin = "fun sum(x: Int, y: Int): Int { return x+y }",
  python = "def sum(x: int, y: int):\n    return x+y",
  lua = "local function sum(x, y) return x+y end",
  typescript = "export function sum(x: number, y: number) { return x+y }",
  c = "int sum(int x, int y) { return x+y; }",
  cpp = "int sum(int x, int y) { return x+y; }",
}
for lang, src in pairs(samples) do
  local d = W.document(src, lang)
  local sig
  W.walk(d.root, function(n)
    if d:text(n) == "sum" then sig = S.describe(d, n) end
  end)
  assert(sig and sig.args[1].key == "x" and sig.args[2].key == "y", lang .. vim.inspect(sig))
  local panel = require("refactoring.signature_panel").open(sig, function() error("Unexpected preview") end)
  assert(vim.bo[panel.buf].filetype == "refactor_signature")
  local marks = vim.api.nvim_buf_get_extmarks(panel.buf, -1, 0, -1, { details = true })
  assert(vim.iter(marks):any(function(mark)
    return (mark[4].hl_group or ""):match("^@.*%." .. lang .. "$")
  end), lang)
  panel:close()
  local w = setmetatable({
    client = {
      supports_method = function()
        return false
      end,
    },
    refs = function()
      return {}
    end,
    notes = {},
  }, { __index = W })
  d.uri = "file:///test"
  d.path = "test"
  local args = { sig.args[2], sig.args[1] }
  S.plan(w, sig, args, sig.returns)
  assert(d:result():find "sum%([^)]*y[^)]*x", lang)
  local values = S.reorder(sig.args, args, { "1", "2" }, {}, "", false)
  assert(table.concat(values, ",") == "2,1")
end
local notes = {}
local values = S.reorder(
  { { key = "x" }, { key = "y" } },
  { { index = 1, key = "a" }, { key = "b", expr = "3" } },
  { "x = 1", "y = sideEffect()" },
  notes,
  "line",
  true
)
assert(#notes == 1 and table.concat(values, ", ") == "b = 3, a = 1")
local src = "fn demo(x: i32) i32 {\n    const y = x + 1;\n    return x + 1;\n}\n"
local a, b = src:find("x + 1", 1, true)
local out = Z.transform(src, a - 1, b, "extract_var", "total")
assert(out:find("const total = x + 1;", 1, true) and out:find("return total;", 1, true), out)
local first, last = src:find("const y = x + 1;", 1, true)
local extracted = Z.transform(
  src:gsub("return x %+ 1;", "return y;"),
  first - 1,
  last,
  "extract_func",
  "inc",
  function()
    return "i32"
  end
)
assert(extracted:find("fn inc(x: i32) i32", 1, true), extracted)
local d = W.document("/// doc\npub fn f() void {}\n\npub fn g() void {}", "zig")
local fn = d.root:named_child(1)
W.remove(d, W.attached(fn))
assert(d:result() == "pub fn g() void {}", d:result())
print "Refactoring cases passed"
