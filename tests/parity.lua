local root = vim.fn.getcwd()
require('lazy').load { plugins = { 'neotest', 'overseer.nvim', 'nvim-dap', 'neogit', 'trouble.nvim', 'telescope.nvim' } }
local failures = {}
local function check(name, fn)
  local ok, err = xpcall(fn, debug.traceback)
  if not ok then
    table.insert(failures, name .. ': ' .. err)
  end
end
for _, test in ipairs {
  'refactoring.nvim/tests/workspace_cases',
  'trouble.nvim/tests/usages',
  'neotest-kotlin/tests/junit',
  'file-history.nvim/tests/snapshots',
  'neogit/tests/changelists',
} do
  check(test, function()
    dofile(root .. '/vendor/' .. test .. '.lua')
  end)
end
check('keys', function()
  for _, key in ipairs { 'se', 'rs', 'rd', 'rt', 'rv', 'rm', 'ri', 'rr', 'lp', 'lf', 'ld', 'll', 'gg', 'dc', 'ns', 'nr', 'oo', 'od', 'or', 'xx', 'xu', 'tt', 'e' } do
    assert(vim.fn.maparg(' ' .. key, 'n') ~= '', key)
  end
  assert(vim.filetype.match { filename = 'foo.mn' } == 'moon')
  assert(require('nvim-web-devicons').get_icon_by_filetype 'moon' == '\u{f186}')
end)
check('everywhere', function()
  local collect = require('telescope').extensions.everywhere.collect
  local data = {
    recent = { { label = 'file', kind = 'Recent', filename = 'a' } },
    files = { { label = 'file', kind = 'Files', filename = 'a' }, { label = 'feature', kind = 'Files', filename = 'b' } },
    symbols = { { label = 'foo', kind = 'Symbols' }, { label = 'Foo', kind = 'Classes' } },
    actions = { { kind = 'Actions', label = 'filter' } },
  }
  assert(#collect(data, '', 'All') == 1)
  local rows = collect(data, 'f', 'All')
  assert(#rows == 5 and rows[3].value.kind == 'Classes' and rows[5].value.kind == 'Actions')
  assert(#collect(data, 'f', 'Files') == 2)
end)
check('runs', function()
  local run = require 'custom.run'
  local s = { recent = {}, path = vim.fn.tempname() }
  for n = 1, 8 do
    run.remember(s, { name = 'test', params = { n = n } })
  end
  local saved = require('custom.project').read(s.path)
  assert(#saved == 6 and saved[1].params.n == 8)
end)
check('sessions', function()
  local sessions = require 'custom.sessions'
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, 'p')
  vim.cmd.cd(dir)
  local name = sessions.name()
  vim.cmd 'edit first.txt'
  vim.cmd 'vsplit second.txt'
  sessions.save()
  local path = vim.v.this_session
  assert(vim.fn.filereadable(path) == 1 and vim.fn.filereadable 'Session.vim' == 0)
  vim.cmd.cd(root)
  assert(name ~= sessions.name())
  vim.uv.fs_unlink(path)
end)
if #failures > 0 then
  print(table.concat(failures, '\n'))
  vim.cmd 'cquit'
end
print 'Parity checks passed'
