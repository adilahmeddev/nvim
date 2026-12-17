local root = vim.fn.tempname()
vim.fn.mkdir(root, 'p')
vim.cmd.cd(root)
vim.fn.writefile({ 'one', 'two' }, root .. '/first.lua')
vim.fn.writefile({ 'second' }, root .. '/second.lua')
vim.v.oldfiles = { root .. '/first.lua' }
vim.o.columns = 162
vim.o.lines = 46
require('telescope').extensions.everywhere.everywhere()
local picker = require('telescope.actions.state').get_current_picker(vim.api.nvim_get_current_buf())
assert(picker)
assert(vim.wait(2000, function()
  return picker.manager and picker.manager:num_results() == 1
end))
picker:set_prompt 'lua'
assert(vim.wait(3000, function()
  return picker.manager:num_results() >= 2
end))
local first = picker.manager:get_entry(1)
assert(first.value.kind == 'Recent', vim.inspect(first))
vim.api.nvim_feedkeys(vim.keycode '<Tab>', 'x', false)
assert(vim.wait(2000, function()
  return picker.manager:num_results() == 2
end))
require('telescope.actions').close(picker.prompt_bufnr)
print 'Telescope passed'
