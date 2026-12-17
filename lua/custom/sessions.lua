local project = require 'custom.project'
local api = vim.api
local dir = vim.fn.stdpath 'data' .. '/project-sessions'
local function name()
  local root = project.root()
  return vim.fs.basename(root):gsub('[^%w._-]', '_') .. '-' .. project.key(root) .. '.vim'
end
local function tools(buf)
  return vim.bo[buf].buftype ~= ''
    or vim.bo[buf].filetype:match '^dap'
    or vim.tbl_contains({ 'neo-tree', 'trouble', 'neotest-summary', 'neotest-output-panel', 'OverseerList', 'ministarter' }, vim.bo[buf].filetype)
end
local function save()
  local opened = false
  for _, buf in ipairs(api.nvim_list_bufs()) do
    if vim.bo[buf].buflisted and not tools(buf) and api.nvim_buf_get_name(buf) ~= '' then
      opened = true
      break
    end
  end
  if not opened then
    return
  end
  local target = name()
  for _, win in ipairs(api.nvim_list_wins()) do
    if api.nvim_win_is_valid(win) and tools(api.nvim_win_get_buf(win)) then
      pcall(api.nvim_win_close, win, true)
    end
  end
  local tmp = target .. '.tmp-' .. vim.fn.getpid()
  local old = vim.o.sessionoptions
  vim.o.sessionoptions = 'buffers,curdir,folds,tabpages,winsize,winpos,localoptions'
  local ok, err = pcall(MiniSessions.write, tmp, { force = true })
  vim.o.sessionoptions = old
  if not ok then
    error(err)
  end
  assert(vim.uv.fs_rename(dir .. '/' .. tmp, dir .. '/' .. target))
  vim.v.this_session = dir .. '/' .. target
end
local function projects()
  local list = {}
  for file, session in pairs(MiniSessions.detected) do
    if file:match '%.vim$' then
      table.insert(list, {
        name = file:gsub('%-%x+%.vim$', ''),
        section = 'Projects',
        time = session.modify_time,
        action = function()
          MiniSessions.read(file)
        end,
      })
    end
  end
  table.sort(list, function(a, b)
    return a.time > b.time
  end)
  return vim.list_slice(list, 1, 8)
end
local M = { save = save, name = name }
function M.setup()
  require('mini.sessions').setup { directory = dir, file = '', autoread = false, autowrite = false, verbose = { write = false } }
  local starter = require 'mini.starter'
  starter.setup { autoopen = false, items = { projects, starter.sections.recent_files(6, true), starter.sections.builtin_actions() } }
  if #api.nvim_list_uis() == 0 then
    return
  end
  api.nvim_create_autocmd('VimEnter', {
    once = true,
    callback = function()
      if vim.fn.argc() ~= 0 or vim.v.this_session ~= '' or vim.bo.modified or api.nvim_buf_get_name(0) ~= '' then
        return
      end
      if MiniSessions.detected[name()] then
        MiniSessions.read(name())
      else
        starter.open()
      end
    end,
  })
  api.nvim_create_autocmd('VimLeavePre', { callback = save })
end
return M
