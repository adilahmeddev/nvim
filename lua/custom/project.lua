local M = {}
function M.root()
  local cwd = vim.uv.cwd()
  return vim.fs.normalize(vim.fs.root(cwd, '.git') or cwd)
end
function M.key(root)
  return vim.fn.sha256(vim.fn.has 'win32' == 1 and root:lower() or root)
end
function M.store(kind, root)
  local dir = vim.fn.stdpath 'data' .. '/' .. kind
  vim.fn.mkdir(dir, 'p')
  return dir .. '/' .. M.key(root)
end
function M.write(path, data)
  local file = path .. '.' .. vim.fn.getpid()
  vim.fn.writefile({ vim.json.encode(data) }, file, 's')
  assert(vim.uv.fs_rename(file, path))
end
function M.read(path, default)
  if vim.uv.fs_stat(path) then
    local ok, data = pcall(function()
      return vim.json.decode(table.concat(vim.fn.readfile(path), '\n'))
    end)
    if ok then
      return data
    end
  end
  return default
end
return M
