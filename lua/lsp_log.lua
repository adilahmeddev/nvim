-- Two-pane floating viewer for the LSP logs (:LspLog).
-- Both panes form one modal: closing either one, or leaving it, closes both.
local M = {}

local GROUP = 'lsp-log-modal'
local MAX_LINES = 10000
local SCALE = 0.9

local state = { wins = {} }

local function sources()
  return {
    vim.fn.stdpath 'config' .. '/log_file.txt',
    vim.lsp.log.get_filename(),
  }
end

local function border()
  local winborder = vim.o.winborder
  if winborder == '' or winborder == 'none' then
    return 'rounded'
  end
  if winborder:find(',', 1, true) then
    return vim.split(winborder, ',', { plain = true })
  end
  return winborder
end

--- Last MAX_LINES lines of `path`, plus the pane title.
local function read_tail(path)
  local name = vim.fn.fnamemodify(path, ':t')
  if vim.fn.filereadable(path) ~= 1 then
    return { '(not found: ' .. path .. ')' }, name
  end

  local lines = vim.fn.readfile(path, '', -MAX_LINES)
  for i, line in ipairs(lines) do
    -- readfile() turns NUL into "\n", which nvim_buf_set_lines() rejects.
    lines[i] = line:gsub('\r$', ''):gsub('\n', ' ')
  end
  if #lines == MAX_LINES then
    name = ('%s (last %d lines)'):format(name, MAX_LINES)
  end
  return lines, name
end

local function make_buffer(lines)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].bufhidden = 'wipe'
  vim.bo[buf].modifiable = false
  vim.bo[buf].filetype = 'log'
  return buf
end

--- Geometry for the left and right pane, as nvim_open_win() configs.
local function layout()
  local cols = vim.o.columns
  local rows = vim.o.lines - vim.o.cmdheight
  local pane_width = math.max(math.floor(cols * SCALE / 2), 12)
  local pane_height = math.max(math.floor(rows * SCALE), 5)
  local row = math.max(math.floor((rows - pane_height) / 2), 0)
  local col = math.max(math.floor((cols - pane_width * 2) / 2), 0)

  local configs = {}
  for i = 1, 2 do
    configs[i] = {
      relative = 'editor',
      row = row,
      col = col + (i - 1) * pane_width,
      -- The border takes one cell on every side.
      width = pane_width - 2,
      height = pane_height - 2,
    }
  end
  return configs
end

local function is_pane(win)
  return vim.tbl_contains(state.wins, win)
end

local function focus_other_pane()
  local current = vim.api.nvim_get_current_win()
  for _, win in ipairs(state.wins) do
    if win ~= current and vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_set_current_win(win)
      return
    end
  end
end

local function set_keymaps(buf)
  local function map(lhs, rhs, desc)
    vim.keymap.set('n', lhs, rhs, { buffer = buf, nowait = true, silent = true, desc = desc })
  end
  map('q', M.close, 'Close LSP logs')
  map('<Esc>', M.close, 'Close LSP logs')
  map('<Tab>', focus_other_pane, 'Switch LSP log pane')
end

local function set_autocmds()
  local group = vim.api.nvim_create_augroup(GROUP, { clear = true })

  vim.api.nvim_create_autocmd('WinClosed', {
    group = group,
    callback = function(args)
      if is_pane(tonumber(args.match)) then
        vim.schedule(M.close)
      end
    end,
  })

  vim.api.nvim_create_autocmd('WinEnter', {
    group = group,
    callback = function()
      vim.schedule(function()
        if #state.wins > 0 and not is_pane(vim.api.nvim_get_current_win()) then
          M.close()
        end
      end)
    end,
  })

  vim.api.nvim_create_autocmd('VimResized', {
    group = group,
    callback = function()
      local configs = layout()
      for i, win in ipairs(state.wins) do
        if vim.api.nvim_win_is_valid(win) then
          vim.api.nvim_win_set_config(win, configs[i])
        end
      end
    end,
  })
end

function M.close()
  local wins = state.wins
  state.wins = {}
  pcall(vim.api.nvim_del_augroup_by_name, GROUP)
  for _, win in ipairs(wins) do
    if vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
  end
end

function M.open()
  M.close()

  local configs = layout()
  local wins = {}
  for i, path in ipairs(sources()) do
    local lines, title = read_tail(path)
    local buf = make_buffer(lines)
    local win = vim.api.nvim_open_win(
      buf,
      i == 1,
      vim.tbl_extend('force', configs[i], {
        style = 'minimal',
        border = border(),
        title = ' ' .. title .. ' ',
        title_pos = 'center',
      })
    )
    vim.wo[win].wrap = false
    vim.wo[win].cursorline = true
    vim.api.nvim_win_set_cursor(win, { #lines, 0 })
    set_keymaps(buf)
    wins[i] = win
  end

  state.wins = wins
  set_autocmds()
end

return M
