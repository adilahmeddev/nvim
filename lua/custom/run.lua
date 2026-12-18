local project = require 'custom.project'
local states = {}
local M = {}
local function state()
  local root = project.root()
  if not states[root] then
    local path = project.store('run-configurations', root) .. '.json'
    states[root] = { root = root, path = path, recent = project.read(path, {}) }
  end
  return states[root]
end
function M.status()
  local s = state()
  if not s.recent[1] then
    return ''
  end
  local status = s.task and ({ RUNNING = 'running', SUCCESS = 'succeeded', FAILURE = 'failed', CANCELED = 'stopped' })[s.task.status]
  return (s.recent[1].name .. (status and ' [' .. status .. ']' or '')):gsub('%%', '%%%%')
end
function M.remember(s, config)
  s.recent = vim.tbl_filter(function(v)
    return not vim.deep_equal(v, config)
  end, s.recent)
  table.insert(s.recent, 1, config)
  s.recent = vim.list_slice(s.recent, 1, 6)
  project.write(s.path, s.recent)
end
local function debug_task(task)
  local dap = task.metadata and task.metadata.dap
  if dap then
    return require('dap').run(dap)
  end
  if task.name == 'cargo run' or task.name == 'cargo test' then
    local cmd = { 'cargo', task.name == 'cargo run' and 'build' or 'test', '--message-format=json' }
    if task.name == 'cargo test' then
      table.insert(cmd, '--no-run')
    end
    vim.system(
      cmd,
      { cwd = task.cwd, text = true },
      vim.schedule_wrap(function(r)
        if r.code ~= 0 then
          return vim.notify(r.stderr, vim.log.levels.ERROR)
        end
        local bins = {}
        for line in r.stdout:gmatch '[^\n]+' do
          local ok, obj = pcall(vim.json.decode, line)
          if ok and type(obj.executable) == 'string' and not vim.tbl_contains(obj.target.kind, 'custom-build') then
            table.insert(bins, obj.executable)
          end
        end
        local function launch(bin)
          if bin then
            require('dap').run { type = 'codelldb', request = 'launch', name = task.name, cwd = task.cwd, program = bin }
          end
        end
        if #bins == 1 then
          launch(bins[1])
        elseif #bins > 1 then
          vim.ui.select(bins, { prompt = 'Debug target' }, launch)
        else
          vim.notify 'No debuggable executable'
        end
      end)
    )
    return
  end
  vim.notify(task.name .. ' cannot be debugged', vim.log.levels.WARN)
end
function M.run(mode)
  local s = state()
  local template = require 'overseer.template'
  local search = { dir = s.root, filetype = vim.bo.filetype }
  template.list(search, function(templates)
    local by_name, rows = {}, {}
    for _, t in ipairs(templates) do
      by_name[t.name] = t
    end
    local current = s.recent[1]
    s.recent = vim.tbl_filter(function(v)
      if by_name[v.name] then
        table.insert(rows, v)
        return true
      end
      vim.notify('Removed missing template ' .. v.name, vim.log.levels.WARN)
      return false
    end, s.recent)
    project.write(s.path, s.recent)
    for _, t in ipairs(templates) do
      if not t.hide then
        table.insert(rows, { name = t.name })
      end
    end
    local function select(row)
      if not row then
        return
      end
      local function start()
        template.build_task(
          by_name[row.name],
          { params = vim.deepcopy(row.params or {}), search = search, disallow_prompt = row.params ~= nil },
          function(err, task)
            if err then
              return vim.notify(err, vim.log.levels.ERROR)
            end
            if not task then
              return
            end
            if mode == 'debug' then
              return debug_task(task)
            end
            M.remember(s, { name = row.name, params = task.from_template.params })
            s.task = task
            task:subscribe('on_complete', function()
              vim.schedule(function()
                vim.cmd.redrawstatus()
              end)
            end)
            task:start()
            vim.cmd.redrawstatus()
          end
        )
      end
      if s.task and s.task:is_running() and row.name == s.recent[1].name then
        vim.ui.select({ 'Cancel', 'Stop and rerun' }, { prompt = row.name .. ' is running' }, function(_, i)
          if i == 2 then
            s.task:stop()
            start()
          end
        end)
      else
        start()
      end
    end
    if mode ~= 'choose' and current and by_name[current.name] then
      return select(current)
    end
    vim.ui.select(rows, {
      prompt = 'Run configuration',
      kind = 'workspace',
      format_item = function(r)
        return r.params and ('Recent · ' .. r.name .. ' ' .. vim.json.encode(r.params)) or 'Template · ' .. r.name
      end,
    }, select)
  end)
end
return M
