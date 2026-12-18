local root = vim.fs.normalize(vim.fn.tempname())
vim.fn.mkdir(root, 'p')
vim.fn.writefile({ 'module example.com/test', '', 'go 1.23' }, root .. '/go.mod')
vim.fn.writefile({ 'package demo', '', 'func Sum(x int, y int) int { return x + y }', '', '// Unused is unused.', 'func Unused() {}' }, root .. '/sum.go')
vim.fn.writefile({ 'package demo', '', 'var answer = Sum(2, 3)' }, root .. '/use.go')
vim.cmd.cd(root)
vim.cmd 'edit sum.go'
assert(
  vim.wait(20000, function()
    return #vim.lsp.get_clients { bufnr = 0, name = 'gopls', method = 'textDocument/references' } > 0
  end, 100),
  'gopls did not attach'
)
vim.api.nvim_win_set_cursor(0, { 3, 5 })
local W = require 'refactoring.workspace'
local S = require 'refactoring.signature'
local w = W.new()
local sig = S.describe(w.doc, w.node)
assert(sig and #sig.args == 2)
S.plan(w, sig, { sig.args[2], sig.args[1] }, sig.returns)
local files = w:changes()
local view = require('trouble').open { mode = 'lsp_references', focus = false }
assert(
  vim.wait(5000, function()
    return view.sections[1].group_usages and #view.sections[1].items == 2
  end),
  vim.inspect(view.sections[1].items)
)
local kinds = vim.tbl_map(function(i)
  return i.usage
end, view.sections[1].items)
print('Usage classes', vim.inspect(kinds))
require('trouble').close 'lsp_references'
assert(#files == 2, vim.inspect(w.notes))
S.run()
assert(vim.bo.filetype == 'refactor_signature')
vim.api.nvim_feedkeys(vim.keycode 'J<CR>', 'x', false)
assert(vim.bo.filetype == 'diff' and W.source(0):find('Sum(3, 2)', 1, true))
vim.api.nvim_feedkeys('q', 'x', false)
assert(not vim.bo.modified)
w.title = 'Signature'
w:apply(files)
assert(#vim.fn.getqflist() == 2)
for _, file in ipairs(files) do
  assert(vim.bo[file.buf].modified)
  if file.path:find('use.go', 1, true) then
    assert(W.source(file.buf):find('Sum(3, 2)', 1, true))
  end
  vim.api.nvim_buf_call(file.buf, function()
    vim.cmd 'silent undo'
  end)
  assert(W.source(file.buf) == file.src)
end
vim.api.nvim_win_set_cursor(0, { 6, 6 })
require('refactoring.safe_delete').run()
assert(vim.bo.filetype == 'diff', vim.bo.filetype)
vim.api.nvim_feedkeys(vim.keycode '<CR>', 'x', false)
assert(not W.source(0):find 'Unused')
assert(vim.fn.readfile(root .. '/sum.go')[6] == 'func Unused() {}')
vim.cmd 'silent undo'
vim.api.nvim_win_set_cursor(0, { 3, 5 })
local move = W.new()
require('refactoring.move').plan(move, { move.node:parent() }, root .. '/moved.go')
assert(vim.bo.filetype == 'diff')
vim.api.nvim_feedkeys(vim.keycode '<CR>', 'x', false)
local moved = vim.fn.bufnr 'moved.go'
assert(moved > 0 and W.source(moved):find 'package demo' and W.source(moved):find 'func Sum', W.source(moved))
assert(not vim.uv.fs_stat(root .. '/moved.go'))
print 'gopls refactoring passed'
