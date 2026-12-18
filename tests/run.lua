-- nvim -u NONE -i NONE -l tests/run.lua [--full]
-- Run each suite in a fresh process, with a deadline and an explicit completion marker.
local tests = {
  { 'tests/parity.lua', 'Parity checks passed' },
  { 'tests/panels.lua', 'Panels passed' },
  { 'tests/restart.lua', 'Restart passed', clean = true },
  { 'tests/search.lua', 'Telescope passed' },
  { 'tests/overseer.lua', 'Overseer passed' },
  { 'vendor/neogit/tests/status_lists.lua', 'Neogit commit passed' },
}
if arg[1] == '--full' then
  vim.list_extend(tests, {
    { 'tests/gopls.lua', 'gopls refactoring passed' },
    { 'vendor/refactoring.nvim/tests/zig_actions.lua', 'Zig AST and formatting passed' },
    { 'vendor/neotest-zig/tests/adapter.lua', 'Zig suite passed' },
    { 'vendor/neotest-zig/tests/discovery.lua', 'Neotest discovery passed' },
    { 'vendor/neotest-zig/tests/debug.lua', 'Debug breakpoint passed' },
    { 'vendor/neotest-kotlin/tests/gradle.lua', 'Gradle test passed', gradle = true },
  })
end
local failed = {}
for _, test in ipairs(tests) do
  local cmd = { vim.v.progpath, '--headless', '-i', 'NONE' }
  if test.clean then
    vim.list_extend(cmd, { '-u', 'NONE' })
  end
  if test.gradle then
    table.insert(cmd, "+lua require('lazy').load{plugins={'neotest'}}")
  end
  vim.list_extend(cmd, { '+luafile ' .. test[1], "+lua vim.cmd('qa!')" })
  local result = vim.system(cmd, { text = true }):wait(test.gradle and 200000 or 95000)
  local output = (result.stdout or '') .. (result.stderr or '')
  if result.code ~= 0 or not output:find(test[2], 1, true) or output:find 'E%d+:' or output:find 'stack traceback' then
    print(test[1], result.code, output)
    table.insert(failed, test[1])
  else
    print(test[2])
  end
end
assert(#failed == 0, table.concat(failed, ', '))
