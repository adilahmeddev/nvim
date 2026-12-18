local root = vim.fn.tempname()
vim.fn.mkdir(root, 'p')
vim.cmd.cd(root)
vim.fn.writefile({ 'one', 'two' }, root .. '/first.lua')
vim.fn.writefile({ 'second' }, root .. '/second.lua')
vim.v.oldfiles = { root .. '/first.lua' }
vim.o.columns = 162
vim.o.lines = 46
vim.api.nvim_create_user_command('PanelFixture', function() end, {})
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
vim.api.nvim_feedkeys(vim.keycode '<Tab><Tab><Tab>', 'x', false)
picker:set_prompt 'PanelFixture'
assert(vim.wait(3000, function()
  local buf = picker.previewer.state.bufnr
  return buf and vim.api.nvim_buf_is_valid(buf) and vim.api.nvim_buf_get_lines(buf, 2, 3, false)[1] == ':PanelFixture'
end))
local marks = vim.api.nvim_buf_get_extmarks(picker.previewer.state.bufnr, vim.api.nvim_get_namespaces().everywhere, 0, -1, {})
assert(#marks == 2)
require('telescope.actions').close(picker.prompt_bufnr)
print 'Telescope passed'
