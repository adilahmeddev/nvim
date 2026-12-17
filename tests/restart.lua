local dir = vim.fs.normalize(vim.fn.tempname())
vim.fn.mkdir(dir, 'p')
local function run(arg, fn)
  local args = { vim.v.progpath, '--embed', '-i', 'NONE' }
  if arg then
    table.insert(args, arg)
  end
  local job = vim.fn.jobstart(args, { cwd = dir, rpc = true })
  local function rpc(method, ...)
    return vim.rpcrequest(job, method, ...)
  end
  rpc('nvim_ui_attach', 100, 32, { rgb = true })
  local function eval(code)
    return rpc('nvim_exec_lua', code, {})
  end
  local ok, err = pcall(function()
    assert(vim.wait(10000, function()
      return eval 'return vim.v.vim_did_enter' == 1
    end, 100))
    fn(eval)
    print(eval "return vim.fn.execute('messages')")
  end)
  vim.rpcnotify(job, 'nvim_command', 'qa!')
  assert(vim.fn.jobwait({ job }, 10000)[1] == 0, 'Exit failed')
  assert(ok, err)
end
run(nil, function(eval)
  assert(eval 'return vim.bo.filetype' == 'ministarter', 'Starter missing')
  eval "vim.cmd('edit first.txt');vim.cmd('vsplit second.txt')"
end)
run(nil, function(eval)
  assert(eval 'return #vim.api.nvim_list_wins()' == 2, 'Did not restore layout')
  assert(eval "return vim.fn.expand('%:t')" == 'second.txt', 'Wrong file restored')
end)
run('another.txt', function(eval)
  assert(eval "return vim.fn.expand('%:t')" == 'another.txt', 'Unexpected restore')
end)
local path = vim.fn.stdpath 'data'
  .. '/project-sessions/'
  .. vim.fs.basename(dir)
  .. '-'
  .. vim.fn.sha256(vim.fn.has 'win32' == 1 and dir:lower() or dir)
  .. '.vim'
assert(vim.uv.fs_unlink(path))
print 'Restart passed'
