local store = require 'file_history.store'
local Panel = require 'custom.panel'
local project = require 'custom.project'
local M = {}
local worker = vim.fs.dirname(debug.getinfo(1, 'S').source:sub(2)) .. '/worker.lua'
local queue, running, warned = {}, false, false
local function warn(err)
  if not warned then
    vim.notify('Local history: ' .. tostring(err), vim.log.levels.WARN)
    warned = true
  end
end
local function config(label)
  local root = project.root()
  local dir = project.store('local-history', root)
  if root == vim.fs.normalize(vim.env.HOME or vim.uv.os_homedir()) or vim.fs.dirname(root) == root or vim.fs.relpath(root, dir) then
    return
  end
  return { root = root, dir = dir, days = M.days, limit = M.limit, label = label }
end
local function next_job()
  if running or not queue[1] then
    return
  end
  running = true
  local job = table.remove(queue, 1)
  local ok, err = pcall(
    vim.system,
    { vim.v.progpath, '-u', 'NONE', '-i', 'NONE', '-l', worker, vim.json.encode(job.config) },
    { text = true },
    vim.schedule_wrap(function(r)
      running = false
      if r.code ~= 0 then
        warn(r.stderr)
      elseif job.done then
        local success, msg = pcall(job.done, job.config)
        if not success then
          warn(msg)
        end
      end
      next_job()
    end)
  )
  if not ok then
    running = false
    warn(err)
  end
end
function M.record(label, done)
  local ok, c = pcall(config, label)
  if not ok then
    return warn(c)
  end
  if not c then
    return
  end
  table.insert(queue, { config = c, done = done })
  next_job()
end
local function content(c, hash)
  return hash and store.read(c.dir .. '/' .. hash) or ''
end
local function show(c, scope)
  local entries = store.entries(c.dir)
  local rows = {}
  for i, path in ipairs(entries) do
    local snap = store.snapshot(path)
    local files = vim.tbl_filter(scope, snap.changed)
    if #files > 0 or #snap.changed == 0 then
      table.insert(rows, { i = i, files = files, label = os.date('%Y-%m-%d %H:%M:%S', snap.time) .. '  ' .. snap.label .. '  ' .. table.concat(files, ', ') })
    end
  end
  if #rows == 0 then
    return vim.notify 'No local history in this scope'
  end
  local function changes(row)
    local snap = store.snapshot(entries[row.i])
    local prev = store.snapshot(entries[row.i + 1])
    local lines, headers = {}, {}
    for _, file in ipairs(row.files) do
      table.insert(headers, #lines + 1)
      table.insert(lines, '--- ' .. file)
      table.insert(lines, '+++ ' .. file)
      vim.list_extend(lines, vim.split(vim.text.diff(content(c, prev.files[file]), content(c, snap.files[file]), { ctxlen = 3 }), '\n'))
    end
    if #lines == 0 then
      table.insert(lines, 'No changes at this label')
    end
    return { title = 'Local History', detail = row.label:sub(1, 19), lines = lines, files = headers }
  end
  local function restore(row, pick)
    local target = store.snapshot(entries[row.i]).files
    local before = store.snapshot(entries[1]).files
    local files = store.changed(before, target, scope)
    if #files == 0 then
      return vim.notify 'No changes'
    end
    local selection = {}
    local panel = Panel.open {
      title = 'Revert files on disk',
      detail = row.label:sub(1, 19),
      ft = 'history_restore',
      height = math.max(5, #files),
      actions = { { 'Space', 'toggle' }, { 'y', 'revert checked files' } },
    }
    local function render()
      local lines, groups = {}, {}
      for i, file in ipairs(files) do
        local action = not before[file] and 'Re-create' or not target[file] and 'Remove' or 'Overwrite'
        groups[i] = ({ ['Re-create'] = 'Added', Remove = 'Removed', Overwrite = 'DiagnosticWarn' })[action]
        lines[i] = ('  [%s]  %-11s%s'):format(selection[i] and 'x' or ' ', action, file)
      end
      panel:render(lines)
      for i, group in ipairs(groups) do
        panel:highlight(i, 2, 5, selection[i] and 'Special' or 'Comment')
        panel:highlight(i, 7, 18, group)
      end
    end
    for i in ipairs(files) do
      selection[i] = not pick
    end
    render()
    panel:map('<Space>', 'Toggle file', function()
      local i = vim.api.nvim_win_get_cursor(panel.win)[1]
      selection[i] = not selection[i]
      render()
    end)
    panel:map('y', 'Confirm revert on disk', function()
      local selected = {}
      for i, file in ipairs(files) do
        if selection[i] then
          table.insert(selected, file)
        end
      end
      if #selected == 0 then
        return vim.notify 'Select files to revert'
      end
      local ok, err = pcall(store.restore, c, selected, before, target)
      if not ok then
        return vim.notify(err, vim.log.levels.ERROR)
      end
      panel:close()
      M.record('Revert ' .. row.label:sub(1, 19))
      vim.cmd 'checktime'
    end)
  end
  require('telescope.pickers')
    .new({}, {
      prompt_title = 'Local History · Enter diff · Ctrl-O open · Ctrl-D compare · Ctrl-R revert · Ctrl-S select files',
      finder = require('telescope.finders').new_table {
        results = rows,
        entry_maker = function(row)
          return {
            value = row,
            ordinal = row.label,
            display = function()
              return row.label, { { { 0, 19 }, 'TelescopeResultsNumber' } }
            end,
          }
        end,
      },
      sorter = require('telescope.config').values.generic_sorter {},
      previewer = require('telescope.previewers').new_buffer_previewer {
        define_preview = function(self, entry)
          vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, changes(entry.value).lines)
          vim.bo[self.state.bufnr].filetype = 'diff'
        end,
      },
      attach_mappings = function(buf, map)
        local function action(key)
          return function()
            local item = require('telescope.actions.state').get_selected_entry()
            if not item then
              return
            end
            local row = item.value
            require('telescope.actions').close(buf)
            if key == 'r' or key == 's' then
              return restore(row, key == 's')
            end
            if key == 'enter' then
              return Panel.diff(changes(row))
            end
            local snap = store.snapshot(entries[row.i])
            local function open(file)
              if not file then
                return
              end
              local old = content(c, snap.files[file])
              if key == 'o' then
                return Panel.open {
                  title = 'Local History',
                  detail = file .. ' · ' .. row.label:sub(1, 19),
                  lines = vim.split(old, '\n'),
                  ft = vim.filetype.match { filename = file } or 'text',
                }
              end
              local path = c.root .. '/' .. file
              local b = vim.fn.bufnr(path)
              local current = b >= 0 and vim.api.nvim_buf_is_loaded(b) and table.concat(vim.api.nvim_buf_get_lines(b, 0, -1, false), '\n')
                or vim.uv.fs_stat(path) and store.read(path)
                or ''
              local lines = { '--- ' .. file .. ' · ' .. row.label:sub(1, 19), '+++ ' .. file .. ' · current' }
              local diff = vim.text.diff(old, current, { ctxlen = 3 })
              vim.list_extend(lines, diff == '' and { 'No differences' } or vim.split(diff, '\n'))
              Panel.diff { title = 'Compare with current', detail = file, lines = lines, files = { 1 } }
            end
            local files = vim.tbl_filter(scope, vim.tbl_keys(snap.files))
            if #files == 1 then
              open(files[1])
            else
              vim.ui.select(files, { prompt = 'Open version' }, open)
            end
          end
        end
        require('telescope.actions').select_default:replace(action 'enter')
        for _, mode in ipairs { 'i', 'n' } do
          for _, key in ipairs { 'r', 's', 'o', 'd' } do
            map(mode, '<C-' .. key .. '>', action(key))
          end
        end
        return true
      end,
    })
    :find()
end
function M.open(kind)
  local path = vim.api.nvim_buf_get_name(0)
  local folder = vim.fs.dirname(path)
  if vim.bo.filetype == 'neo-tree' then
    local node = require('neo-tree.sources.manager').get_state('filesystem').tree:get_node()
    path = node.path
    folder = node.type == 'directory' and path or vim.fs.dirname(path)
  end
  M.record('External change', function(c)
    show(c, function(f)
      local absolute = vim.fs.normalize(c.root .. '/' .. f)
      return kind == 'project' or kind == 'file' and absolute == vim.fs.normalize(path) or kind == 'folder' and vim.fs.relpath(folder, absolute) ~= nil
    end)
  end)
end
function M.consumer(client)
  client.listeners.results = function(_, results, partial)
    if partial then
      return
    end
    local status = 'passed'
    for _, r in pairs(results) do
      if r.status == 'failed' then
        status = 'failed'
      end
    end
    vim.schedule(function()
      M.record('Tests ' .. status)
    end)
  end
  return {}
end
function M.setup(opts)
  M.days = opts.days or 30
  M.limit = opts.limit or 1024 * 1024
  if #vim.api.nvim_list_uis() == 0 then
    return
  end
  local group = vim.api.nvim_create_augroup('ProjectHistory', { clear = true })
  local function listen(events, pattern, fn)
    vim.api.nvim_create_autocmd(events, { group = group, pattern = pattern, callback = fn })
  end
  local pending = false
  listen('BufWritePost', '*', function(e)
    if pending or vim.bo[e.buf].buftype ~= '' then
      return
    end
    pending = true
    vim.schedule(function()
      pending = false
      M.record 'Save'
    end)
  end)
  listen({ 'VimEnter', 'DirChanged', 'FocusGained', 'FileChangedShellPost' }, '*', function()
    M.record 'External change'
  end)
  listen('User', { 'NeogitCommitComplete', 'NeogitBranchCheckout' }, function()
    M.record 'External change'
  end)
  listen('User', 'RefactoringApplied', function(e)
    M.record(e.data and e.data.title or 'Refactor')
  end)
  -- Detect commits and branch switches made by another terminal while focused.
  local timer = vim.uv.new_timer()
  local last = {}
  local checking = false
  timer:start(
    1000,
    5000,
    vim.schedule_wrap(function()
      local root = project.root()
      if checking or not vim.uv.fs_stat(root .. '/.git') then
        return
      end
      checking = true
      vim.system(
        { 'git', 'log', '-1', '--format=%h %D' },
        { cwd = root, text = true },
        vim.schedule_wrap(function(result)
          checking = false
          if result.code ~= 0 or project.root() ~= root then
            return
          end
          if last[root] and last[root] ~= result.stdout then
            M.record 'External change'
          end
          last[root] = result.stdout
        end)
      )
    end)
  )
  listen('VimLeavePre', '*', function()
    timer:stop()
    timer:close()
    if pending then
      M.record 'Save'
    end
    vim.wait(3000, function()
      return not running and #queue == 0
    end)
  end)
end
return M
