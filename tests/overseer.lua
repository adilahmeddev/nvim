local dir = vim.fn.tempname()
vim.fn.mkdir(dir, 'p')
vim.cmd.cd(dir)
local over = require 'overseer'
local project = require 'custom.project'
local path = project.store('run-configurations', project.root()) .. '.json'
local count = 0
over.register_template {
  name = 'Local test',
  params = { message = { type = 'string', default = 'remembered' } },
  builder = function(params)
    assert(params.message == 'remembered')
    count = count + 1
    return { name = 'Local test', cmd = { vim.v.progpath, '-u', 'NONE', '--headless', '+qa!' } }
  end,
}
local select = vim.ui.select
vim.ui.select = function(rows, _, cb)
  for _, row in ipairs(rows) do
    if row.name == 'Local test' then
      return cb(row)
    end
  end
  error 'No test template'
end
require('custom.run').run 'choose'
assert(
  vim.wait(10000, function()
    return require('custom.run').status():find 'succeeded'
  end),
  require('custom.run').status()
)
assert(project.read(path)[1].params.message == 'remembered')
vim.ui.select = function()
  error 'Unexpected chooser'
end
package.loaded['custom.run'] = nil
require('custom.run').run 'run'
assert(vim.wait(10000, function()
  return count == 2 and require('custom.run').status():find 'succeeded'
end))
vim.ui.select = select
vim.uv.fs_unlink(path)
print 'Overseer passed'
