local store = require 'file_history.store'
local root = vim.fs.normalize(vim.fn.tempname())
vim.fn.mkdir(root, 'p')
local c = { root = root, dir = vim.fs.normalize(vim.fn.tempname()), limit = 64, days = 30, label = 'Save' }
vim.fn.writefile({ 'secret' }, root .. '/.gitignore')
vim.fn.writefile({ 'password' }, root .. '/secret')
vim.fn.writefile({ string.rep('x', 70) }, root .. '/large')
vim.fn.writefile({ 'first' }, root .. '/small')
local worker = vim.api.nvim_get_runtime_file('lua/file_history/worker.lua', false)[1]
local r = vim.system({ vim.v.progpath, '-u', 'NONE', '-i', 'NONE', '-l', worker, vim.json.encode(c) }):wait()
assert(r.code == 0, r.stderr)
local first = store.snapshot(store.entries(c.dir)[1])
assert(first.files.small and not first.files.secret and not first.files.large, vim.inspect(first))
vim.uv.fs_unlink(root .. '/small')
vim.fn.writefile({ 'second' }, root .. '/later')
c.label = 'External change'
store.capture(c)
local second = store.snapshot(store.entries(c.dir)[1])
assert(#second.changed == 2)
store.restore(c, second.changed, second.files, first.files)
assert(vim.fn.readfile(root .. '/small')[1] == 'first')
assert(not vim.uv.fs_stat(root .. '/later') and vim.uv.fs_stat(root .. '/secret'))
assert(not pcall(store.restore, c, { '../outside' }, {}, {}))
print 'History passed'
