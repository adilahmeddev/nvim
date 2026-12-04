-- Floating modal viewer for nvim's LSP log (:LspLog).
-- Closing the window, or leaving it, dismisses the modal.
local M = {}

local GROUP = 'lsp-log-modal'
local MAX_LINES = 10000
local SCALE = 0.9

local state = { win = nil }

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

--- Last MAX_LINES lines of `path`, plus the window title.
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

--- Centered geometry, as an nvim_open_win() config.
local function layout()
  local cols = vim.o.columns
  local rows = vim.o.lines - vim.o.cmdheight
  local outer_width = math.max(math.floor(cols * SCALE), 12)
  local outer_height = math.max(math.floor(rows * SCALE), 5)

  return {
    relative = 'editor',
    row = math.max(math.floor((rows - outer_height) / 2), 0),
    col = math.max(math.floor((cols - outer_width) / 2), 0),
    -- The border takes one cell on every side.
    width = outer_width - 2,
    height = outer_height - 2,
  }
end

local function set_keymaps(buf)
  for _, lhs in ipairs { 'q', '<Esc>' } do
    vim.keymap.set('n', lhs, M.close, { buffer = buf, nowait = true, silent = true, desc = 'Close LSP log' })
  end
end

local function set_autocmds()
  local group = vim.api.nvim_create_augroup(GROUP, { clear = true })

  vim.api.nvim_create_autocmd('WinClosed', {
    group = group,
    callback = function(args)
      if tonumber(args.match) == state.win then
        vim.schedule(M.close)
      end
    end,
  })

  vim.api.nvim_create_autocmd('WinEnter', {
    group = group,
    callback = function()
      vim.schedule(function()
        if state.win and vim.api.nvim_get_current_win() ~= state.win then
          M.close()
        end
      end)
    end,
  })

  vim.api.nvim_create_autocmd('VimResized', {
    group = group,
    callback = function()
      if state.win and vim.api.nvim_win_is_valid(state.win) then
        vim.api.nvim_win_set_config(state.win, layout())
      end
    end,
  })
end

function M.close()
  local win = state.win
  state.win = nil
  pcall(vim.api.nvim_del_augroup_by_name, GROUP)
  if win and vim.api.nvim_win_is_valid(win) then
    pcall(vim.api.nvim_win_close, win, true)
  end
end

function M.open()
  M.close()

  local lines, title = read_tail(vim.lsp.log.get_filename())
  local buf = make_buffer(lines)
  local win = vim.api.nvim_open_win(
    buf,
    true,
    vim.tbl_extend('force', layout(), {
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

  state.win = win
  set_autocmds()
end

return M
