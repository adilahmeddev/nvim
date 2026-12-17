local lib = require 'neotest.lib'
local M = { name = 'neotest-zig' }
local diagnostics = vim.api.nvim_create_namespace 'neotest-zig.compiler'
local base = vim.fs.dirname(debug.getinfo(1, 'S').source:sub(2)) .. '/../../zig/'
local excluded = { ['zig-cache'] = true, ['.zig-cache'] = true, ['zig-out'] = true, ['.git'] = true, node_modules = true }

function M.root(path)
  return vim.fs.root(path, 'build.zig') or vim.fs.root(path, '.git') or vim.fs.normalize(vim.uv.cwd())
end
function M.filter_dir(name)
  return not excluded[name]
end
function M.is_test_file(path)
  return vim.endswith(path, '.zig') and lib.files.read(path):match '%f[%w]test%s+["%w_@]' ~= nil
end

function M.discover_positions(path)
  local src = lib.files.read(path)
  local root = vim.treesitter.get_string_parser(src, 'zig'):parse()[1]:root()
  local positions = { { name = vim.fs.basename(path), path = path, type = 'file', range = { root:range() } } }
  local function visit(node, prefix)
    local kind = node:type()
    if kind == 'test_declaration' then
      local name = node:named_child(0)
      if name:type() == 'block' then
        return
      end
      local text = vim.treesitter.get_node_text(name, src)
      local label = text:gsub('^@?"(.*)"$', '%1')
      local suffix = (name:type() == 'string' and 'test.' or 'decltest.') .. label
      table.insert(positions, { name = prefix .. label, suffix = '.' .. prefix .. suffix, type = 'test', path = path, range = { node:range() } })
    elseif kind == 'variable_declaration' then
      prefix = prefix .. vim.treesitter.get_node_text(node:named_child(0), src) .. '.'
    end
    for child in node:iter_children() do
      if child:named() then
        visit(child, prefix)
      end
    end
  end
  visit(root, '')
  return lib.positions.parse_tree(positions)
end

function M.build_spec(args)
  local pos = args.tree:data()
  local cwd = M.root(pos.path)
  local build = cwd .. '/build.zig'
  local is_build = vim.uv.fs_stat(build) and lib.files.read(build):match '%.step%s*%(%s*"test"'
  if pos.type == 'dir' and not is_build then
    return
  end
  require('nio').scheduler()
  vim.diagnostic.reset(diagnostics)
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, 'p')
  local runner = dir .. '/runner.zig'
  assert(vim.uv.fs_copyfile(base .. 'neotest_runner.zig', runner))
  local suffix = pos.suffix and (vim.fs.basename(pos.path):gsub('%.zig$', '') .. pos.suffix) or ''
  vim.fn.writefile({ 'pub const filter = ' .. vim.json.encode(suffix) .. ';' }, dir .. '/options.zig')
  local spec = { cwd = cwd, context = {}, command = { 'zig', 'test', pos.path, '--test-runner', runner } }
  if is_build and pos.type ~= 'test' then
    local wrapper = cwd .. '/.neotest-' .. vim.fn.fnamemodify(dir, ':t') .. '-' .. vim.fn.getpid() .. '.zig'
    assert(vim.uv.fs_copyfile(base .. 'neotest_build.zig', wrapper, { excl = true }))
    spec.context.wrapper = wrapper
    spec.command = { 'zig', 'build', 'test', '--build-file', wrapper, '-Dneotest-runner=' .. runner }
  elseif args.strategy == 'dap' then
    local exe = dir .. '/tests' .. (vim.fn.has 'win32' == 1 and '.exe' or '')
    vim.list_extend(spec.command, { '--test-no-exec', '-femit-bin=' .. exe })
    local future = require('nio').control.future()
    vim.system(spec.command, { cwd = cwd, text = true }, function(r)
      future.set(r)
    end)
    local r = future.wait()
    require('nio').scheduler()
    assert(r.code == 0, r.stderr)
    spec.strategy = { type = 'codelldb', request = 'launch', name = 'Zig test', terminal = 'console', program = exe, cwd = cwd }
  end
  if args.strategy ~= 'dap' and vim.fn.has 'win32' == 1 then
    spec.strategy = require 'neotest-zig.process'
  end
  return spec
end

function M.results(spec, result, tree)
  if spec.context.wrapper then
    os.remove(spec.context.wrapper)
  end
  local text = lib.files.read(result.output):gsub('\r', ''):gsub('\27%[[%d;]*m', '')
  require('nio').scheduler()
  local out = {}
  for name, msg, status, ns in text:gmatch 'NEOTEST%-BEGIN ([^\n]+)\n(.-)NEOTEST%-END (%w+) (%d+)' do
    for _, pos in tree:iter() do
      if pos.suffix and vim.endswith(name, pos.suffix) and not out[pos.id] then
        local duration = tonumber(ns) / 1e6
        local line = msg:match(vim.pesc(vim.fs.basename(pos.path)) .. ':(%d+):')
        out[pos.id] = {
          status = status,
          output = result.output,
          duration = duration,
          short = ('%.2f ms\n%s'):format(duration, msg),
          errors = status == 'failed' and { { message = vim.trim(msg), line = line and tonumber(line) - 1 or pos.range[1] } } or {},
        }
        break
      end
    end
  end
  if not next(out) or text:match '%.zig:%d+:%d+: error:' then
    local line = text:match '%.zig:(%d+):%d+: error:'
    local problems = {}
    for file, row, col, msg in text:gmatch '([^\n]-%.zig):(%d+):(%d+): error: ([^\n]+)' do
      file = vim.trim(file)
      local path = (file:match '^%a:' or file:sub(1, 1) == '/') and file or vim.fs.joinpath(spec.cwd, file)
      local buf = vim.fn.bufadd(path)
      problems[buf] = problems[buf] or {}
      table.insert(
        problems[buf],
        { lnum = tonumber(row) - 1, col = tonumber(col) - 1, message = msg, source = 'zig test', severity = vim.diagnostic.severity.ERROR }
      )
    end
    for buf, errors in pairs(problems) do
      vim.diagnostic.set(diagnostics, buf, errors)
    end
    for _, p in tree:iter() do
      if p.type == 'test' and not out[p.id] then
        out[p.id] = { status = 'failed', short = text, output = result.output, errors = { { message = text, line = tonumber(line or 1) - 1 } } }
      end
    end
    out[tree:data().id] = { status = 'failed', short = text, output = result.output, errors = { { message = text, line = tonumber(line or 1) - 1 } } }
  end
  return out
end
return M
