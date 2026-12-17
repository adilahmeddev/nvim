local Z = require "refactoring.zig"
local function check(src, needle, action, verify)
  local a, b = src:find(needle, 1, true)
  local result = Z.transform(src, a - 1, b, action, "extracted", function()
    return "i32"
  end)
  local function zig(cmd, stdin)
    local r = vim.system({ "zig", cmd, cmd == "fmt" and "--stdin" or nil }, { stdin = stdin, text = true }):wait()
    assert(r.code == 0, r.stderr .. "\n" .. stdin)
    return r.stdout
  end
  local formatted = zig("fmt", result)
  zig("ast-check", formatted)
  assert(formatted == zig("fmt", formatted))
  assert(formatted:find(verify, 1, true), formatted)
end
local src = "fn demo(x: i32) i32 {\n    const y = x + 1;\n    return y;\n}\n"
check(src, "x + 1", "extract_var", "const extracted = x + 1;")
check(src, "const y = x + 1;", "extract_func", "fn extracted(x: i32) i32")
check(src, "y", "inline_var", "return (x + 1);")
check(
  "fn other(x: i32) !i32 { return x; }\nfn demo(x: i32) !i32 {\n const y = try other(x);\n return y;\n}\n",
  "const y = try other(x);",
  "extract_func",
  "try extracted(x)"
)
check(
  "fn inc(x: i32) i32 { return x + 1; }\nfn f() i32 { return inc(2); }",
  "inc(2)",
  "inline_func",
  "return ((2) + 1);"
)
local reassign = "fn f() i32 { var x: i32 = 1; x += 1; return x; }"
local a = reassign:find "x"
assert(not pcall(Z.transform, reassign, a - 1, a, "inline_var"))
check('const std = @import("std");\n' .. src, "y", "print_var", "std.debug.print(")
print "Zig AST and formatting passed"
