require('lazy').load { plugins = { 'neotest' } }
local dap = require 'dap'
local adapter = require 'neotest-zig'
local dir = vim.fn.tempname()
vim.fn.mkdir(dir, 'p')
local path = dir .. '/debug_case.zig'
vim.fn.writefile({ 'const std = @import("std");', 'test "breakpoint" {', '    std.debug.print("hello\\n", .{});', '}' }, path)
vim.cmd.cd(dir)
vim.cmd.edit 'debug_case.zig'
vim.api.nvim_win_set_cursor(0, { 3, 4 })
dap.set_breakpoint()
local hit, done, err
dap.listeners.after.event_stopped['debug-test'] = function(session, body)
  if body.reason == 'breakpoint' then
    hit = true
    vim.defer_fn(function()
      dap.continue()
    end, 300)
  end
end
dap.listeners.after.event_terminated['debug-test'] = function()
  done = true
end
require('nio').run(function()
  local tree = adapter.discover_positions(path)
  local spec = adapter.build_spec { tree = tree:children()[1], strategy = 'dap' }
  dap.run(spec.strategy)
end, function(ok, e)
  if not ok then
    err = e
  end
end)
vim.wait(50000, function()
  return done or err
end)
assert(hit, err or 'No breakpoint hit')
print 'Debug breakpoint passed'
