local api = vim.api
local W = require 'refactoring.workspace'
local S = require 'refactoring.signature'
local source, win = api.nvim_get_current_buf(), api.nvim_get_current_win()
local function press(key)
  api.nvim_feedkeys(vim.keycode(key), 'x', false)
end
local function check_panel(ft)
  local cfg = api.nvim_win_get_config(0)
  assert(cfg.relative == 'editor' and cfg.title and cfg.footer and cfg.border)
  assert(vim.bo.filetype == ft and not vim.bo.modifiable and not vim.bo.buflisted, vim.bo.filetype)
  assert(vim.bo.bufhidden == 'wipe' and vim.wo.cursorline)
  if ft == 'diff' then
    assert(vim.treesitter.highlighter.active[api.nvim_get_current_buf()] or vim.bo.syntax == 'diff')
  end
  assert(#api.nvim_buf_get_extmarks(0, api.nvim_get_namespaces()['custom.panel'], 0, -1, {}) > 0)
end
local function cancel(key)
  local buf = api.nvim_get_current_buf()
  press(key or 'q')
  assert(not api.nvim_buf_is_valid(buf) and api.nvim_get_current_win() == win and api.nvim_get_current_buf() == source)
end

local doc = W.document('package p\nfunc sum(x int, y int) int { return x + y }', 'go')
local sig = S.describe(doc, doc.root:named_descendant_for_range(1, 5, 1, 5))
local preview
local function open()
  return require('refactoring.signature_panel').open(sig, function(p, args, ret)
    preview = { args = args, ret = ret }
    p:close()
  end)
end
local p = open()
check_panel 'refactor_signature'
vim.o.columns = 54
api.nvim_exec_autocmds('VimResized', {})
assert(api.nvim_win_get_width(p.win) <= 52)
vim.o.columns = 162
vim.o.lines = 46
press 'J'
assert(api.nvim_get_current_line():find 'x int')
press 'd'
assert(api.nvim_buf_line_count(0) == 2)
press 'u'
assert(api.nvim_get_current_line():find 'x int')
cancel '<Esc>'
assert(not preview)

api.nvim_exec_autocmds('UIEnter', {})
assert(vim.ui.input == Snacks.input.input)
open()
press 'e'
assert(vim.bo.filetype == 'snacks_input' and api.nvim_get_current_line() == 'x int')
press 'q'
assert(vim.wait(1000, function()
  return vim.bo.filetype == 'refactor_signature'
end))
local input = vim.ui.input
local answers = { 'total int', 'limit int', '42', 'float64' }
vim.ui.input = function(_, cb)
  cb(table.remove(answers, 1))
end
press 'e'
press 'a'
press 'J'
press 'G'
press 'e'
press '<CR>'
vim.ui.input = input
assert(preview.ret == 'float64' and preview.args[1].raw == 'total int')
assert(preview.args[2].index == 2 and preview.args[3].expr == '42' and not preview.args[3].index)
assert(api.nvim_get_current_win() == win)

local w = setmetatable({
  notes = { 'Check callers' },
  changes = function()
    return { { path = 'a.go', src = 'x', after = 'y' }, { path = 'b.go', src = 'one', after = 'two' } }
  end,
  apply = function()
    error 'Unexpected apply'
  end,
  conflict = true,
}, { __index = W })
w:preview 'Move'
check_panel 'diff'
assert(vim.fn.maparg('<CR>', 'n', false, true).buffer ~= 1)
press ']f'
assert(api.nvim_get_current_line() == '--- a.go')
press ']f'
assert(api.nvim_get_current_line() == '--- b.go')
press '[f'
assert(api.nvim_get_current_line() == '--- a.go')
cancel()
w.conflict, w.widen = false, true
w:preview 'Move'
local select = vim.ui.select
vim.ui.select = function(_, _, cb)
  cb('Cancel', 1)
end
press '<CR>'
vim.ui.select = select
check_panel 'diff'
cancel()
require('lazy').load { plugins = { 'telescope.nvim' } }
vim.ui.select({ 'Recent · Run' }, { prompt = 'Run configuration', kind = 'workspace' }, function() end)
local picker = require('telescope.actions.state').get_current_picker(api.nvim_get_current_buf())
assert(vim.wait(2000, function()
  return picker.manager and picker.manager:num_results() == 1
end))
local entry = picker.manager:get_entry(1)
local label, highlights = entry.display(entry)
assert(label == 'Recent · Run' and highlights[1][2] == 'Special')
require('telescope.actions').close(picker.prompt_bufnr)

local history = require 'file_history.project'
local store = require 'file_history.store'
local c = { root = vim.fn.tempname(), dir = vim.fn.tempname(), label = 'First', days = 1, limit = 1024 }
vim.fn.mkdir(c.root, 'p')
local path = c.root .. '/example.lua'
vim.fn.writefile({ 'return 1' }, path)
store.capture(c)
c.label = 'Second'
vim.fn.writefile({ 'return 2' }, path)
store.capture(c)
local record = history.record
history.record = function(_, done)
  if done then
    done(c)
  end
end
local function timeline(key)
  history.open 'project'
  local state = require 'telescope.actions.state'
  local picker = state.get_current_picker(api.nvim_get_current_buf())
  picker:set_prompt 'First'
  assert(vim.wait(3000, function()
    local entry = state.get_selected_entry()
    return entry and entry.value.i == 2
  end))
  press(key)
end
timeline '<CR>'
check_panel 'diff'
cancel()
timeline '<C-o>'
assert(vim.bo.filetype == 'lua' and api.nvim_get_current_line() == 'return 1' and not vim.bo.modifiable)
assert(vim.treesitter.highlighter.active[api.nvim_get_current_buf()])
cancel()
timeline '<C-d>'
check_panel 'diff'
assert(W.source(0):find('+return 2', 1, true))
cancel()
timeline '<C-r>'
check_panel 'history_restore'
assert(api.nvim_get_current_line():find('[x]', 1, true))
cancel()
assert(vim.fn.readfile(path)[1] == 'return 2')
timeline '<C-s>'
check_panel 'history_restore'
assert(api.nvim_get_current_line():find('[ ]', 1, true))
press '<Space>'
press 'y'
assert(vim.fn.readfile(path)[1] == 'return 1')
history.record = record

require('lazy').load { plugins = { 'neotest', 'nvim-dap' } }
local proc
require('nio').run(function()
  proc = require 'neotest-zig.process' { command = { vim.v.progpath, '-u', 'NONE', '--headless', "+echo 'NEOTEST-END passed 123'", '+qa!' } }
end)
assert(vim.wait(3000, function()
  return proc and proc.is_complete()
end))
proc.attach()
assert(vim.wait(1000, function()
  return vim.bo.filetype == 'log'
end))
check_panel 'log'
assert(api.nvim_get_current_line():find('passed · 0.00 ms', 1, true))
cancel()
local dap = require 'dap'
local result
vim.ui.input = function(opts, cb)
  assert(opts.completion == 'file')
  cb(nil)
end
coroutine.wrap(function()
  result = dap.configurations.zig[1].program()
end)()
assert(vim.wait(1000, function()
  return result == dap.ABORT
end))
vim.ui.input = input
print 'Panels passed'
