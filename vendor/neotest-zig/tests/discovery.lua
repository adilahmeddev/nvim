local dir = vim.fn.tempname()
vim.fn.mkdir(dir, 'p')
vim.cmd.cd(dir)
vim.fn.writefile({ 'test "ok" {}', 'test "ok extended" { return error.Bad; }' }, dir .. '/sample.zig')
vim.cmd.edit 'sample.zig'
require('lazy').load { plugins = { 'neotest' } }
local nt = require 'neotest'
nt.run.run()
local function counts()
  for _, id in ipairs(nt.state.adapter_ids()) do
    if id:find 'neotest%-zig' then
      return nt.state.status_counts(id)
    end
  end
end
assert(
  vim.wait(15000, function()
    return counts() and counts().passed == 1
  end, 100),
  vim.inspect(counts())
)
assert(counts().total == 2 and counts().failed == 0)
vim.api.nvim_buf_set_lines(0, -1, -1, false, { 'test "new" {}' })
vim.cmd 'write'
assert(
  vim.wait(10000, function()
    return counts().total == 3
  end, 100),
  vim.inspect(counts())
)
print 'Neotest discovery passed'
