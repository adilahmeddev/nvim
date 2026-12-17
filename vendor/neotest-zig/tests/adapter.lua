require('lazy').load { plugins = { 'neotest' } }
local adapter = require 'neotest-zig'
local dir = vim.fn.tempname()
vim.fn.mkdir(dir, 'p')
local path = dir .. '/suite.zig'
vim.fn.writefile(
  {
    'const std = @import("std");',
    'test "ok" {}',
    'test "ok longer" {return error.Bad;}',
    'test "skip" {return error.SkipZigTest;}',
    'test "leak" {_ = try std.testing.allocator.create(u8);}',
    'const X = struct { test "nested" {} };',
    'test X { _ = X; }',
  },
  path
)
vim.cmd.cd(dir)
local done = false
require('nio').run(function()
  local tree = adapter.discover_positions(path)
  local function run(scope)
    local spec = adapter.build_spec { tree = scope }
    local proc = vim.system(spec.command, { cwd = spec.cwd, text = true }):wait()
    local output = dir .. '/out'
    vim.fn.writefile(vim.split(proc.stderr .. proc.stdout, '\n'), output)
    local results = adapter.results(spec, { code = proc.code, output = output }, scope)
    if not next(results) then
      error(proc.stderr)
    end
    return results
  end
  local tests = tree:children()
  assert(#tests == 6)
  local nearest = run(tests[1])
  assert(nearest[tests[1]:data().id].status == 'passed')
  local results = run(tree)
  for i, status in ipairs { 'passed', 'failed', 'skipped', 'failed', 'passed', 'passed' } do
    assert((results[tests[i]:data().id] or {}).status == status, tests[i]:data().name)
  end
  vim.fn.writefile(
    {
      'const std = @import("std");',
      'pub fn build(b: *std.Build) void {',
      'const t = b.addTest(.{ .root_module = b.createModule(.{ .root_source_file = b.path("suite.zig"), .target=b.graph.host }) });',
      'b.step("test","Run").dependOn(&b.addRunArtifact(t).step);',
      '}',
    },
    dir .. '/build.zig'
  )
  local built = run(tree)
  assert((built[tests[1]:data().id] or {}).status == 'passed')
  local debug = adapter.build_spec { tree = tests[1], strategy = 'dap' }
  assert(debug.strategy.type == 'codelldb' and vim.uv.fs_stat(debug.strategy.program))
  vim.fn.writefile({ 'test "ok" { _ = broken; }' }, path)
  local broken = run(tests[1])
  assert(broken[tests[1]:data().id].errors[1].line == 0)
  assert(#vim.diagnostic.get(vim.fn.bufnr(path), { namespace = vim.api.nvim_get_namespaces()['neotest-zig.compiler'] }) > 0)
  print 'Zig suite passed'
end, function(ok, err)
  done = true
  if not ok then
    print(err)
    vim.cmd 'cquit'
  end
end)
assert(vim.wait(90000, function()
  return done
end))
