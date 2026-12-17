-- Content-addressed project snapshots. The worker owns writes, never the project index.
local M = {}
local uv = vim.uv
function M.read(path)
  local f = assert(io.open(path, 'rb'))
  local data = f:read '*a'
  f:close()
  return data
end
local function write(path, data)
  local tmp = path .. '.tmp-' .. vim.fn.getpid()
  local f = assert(io.open(tmp, 'wb'))
  assert(f:write(data))
  assert(f:close())
  assert(uv.fs_rename(tmp, path))
end
function M.entries(dir)
  local paths = vim.fn.globpath(dir, '*.json', false, true)
  table.sort(paths, function(a, b)
    return a > b
  end)
  return paths
end
function M.snapshot(path)
  return path and vim.json.decode(M.read(path)) or { files = {} }
end
function M.changed(a, b, scope)
  local out = {}
  for file in pairs(vim.tbl_extend('force', a, b)) do
    if a[file] ~= b[file] and (not scope or scope(file)) then
      table.insert(out, file)
    end
  end
  table.sort(out)
  return out
end
local function head(root)
  if not uv.fs_stat(root .. '/.git') then
    return ''
  end
  local r = vim.system({ 'git', '-C', root, 'log', '-1', '--format=%h %D' }, { text = true }):wait()
  return vim.trim(r.stdout or '')
end
function M.scan(config)
  local root, dir = config.root, config.dir
  local r = vim.system({ 'rg', '--files', '-0', '--hidden', '--no-require-git', '-g', '!.git', '-g', '!**/.git/**' }, { cwd = root }):wait()
  assert(r.code == 0 or r.code == 1, r.stderr)
  local files = {}
  for file in r.stdout:gmatch '[^%z]+' do
    file = file:gsub('\\', '/')
    local path = root .. '/' .. file
    local stat = uv.fs_lstat(path)
    if stat and stat.type == 'file' and stat.size <= config.limit then
      local content = M.read(path)
      local hash = vim.fn.sha256(vim.base64.encode(content))
      if not uv.fs_stat(dir .. '/' .. hash) then
        write(dir .. '/' .. hash, content)
      end
      files[file] = hash
    end
  end
  return files
end
function M.capture(config)
  local dir = config.dir
  vim.fn.mkdir(dir, 'p', 448)
  local paths = M.entries(dir)
  local prev = M.snapshot(paths[1])
  local files = M.scan(config)
  local changed = M.changed(files, prev.files)
  local git = head(config.root)
  local label = config.label
  if prev.head and prev.head ~= git then
    label = label .. ' · HEAD ' .. git
  end
  if not paths[1] or #changed > 0 or label ~= 'External change' then
    local entry = { time = os.time(), files = files, changed = changed, label = label, head = git }
    local sec, usec = uv.gettimeofday()
    local path = dir .. ('/%d-%06d-%d.json'):format(sec, usec, vim.fn.getpid())
    write(path, vim.json.encode(entry))
    table.insert(paths, 1, path)
  end
  local cutoff = os.time() - config.days * 86400
  if #paths > 1 and vim.fn.getftime(paths[#paths]) < cutoff then
    local live = {}
    for i, path in ipairs(paths) do
      if i > 1 and vim.fn.getftime(path) < cutoff then
        assert(uv.fs_unlink(path))
      else
        for _, hash in pairs(M.snapshot(path).files) do
          live[hash] = true
        end
      end
    end
    for name in vim.fs.dir(dir) do
      if #name == 64 and name:match '^%x+$' and not live[name] then
        uv.fs_unlink(dir .. '/' .. name)
      end
    end
  end
end
function M.restore(config, files, before, target)
  local paths = {}
  for _, file in ipairs(files) do
    local path = vim.fs.normalize(config.root .. '/' .. file)
    assert(vim.fs.relpath(config.root, path) == file and not file:match '^%.git/', 'Unsafe history path')
    local parent = vim.fs.dirname(path)
    while not uv.fs_stat(parent) do
      parent = vim.fs.dirname(parent)
    end
    assert(vim.fs.relpath(uv.fs_realpath(config.root), uv.fs_realpath(parent)), 'Path escapes project')
    local buf = vim.fn.bufnr(path)
    assert(buf < 0 or not vim.bo[buf].modified, 'Unsaved edits in ' .. path)
    local stat = uv.fs_lstat(path)
    assert(
      (not stat and not before[file]) or (stat and stat.type == 'file' and before[file] and M.read(path) == M.read(config.dir .. '/' .. before[file])),
      'File changed or excluded: ' .. file
    )
    if target[file] then
      assert(uv.fs_stat(config.dir .. '/' .. target[file]), 'Snapshot expired')
    end
    paths[file] = path
  end
  for file, path in pairs(paths) do
    if target[file] then
      vim.fn.mkdir(vim.fs.dirname(path), 'p')
      local mode = (uv.fs_stat(path) or {}).mode
      write(path, M.read(config.dir .. '/' .. target[file]))
      if mode then
        uv.fs_chmod(path, mode)
      end
    else
      assert(uv.fs_unlink(path))
    end
  end
end
return M
