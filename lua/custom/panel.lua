-- Shared keyboard-driven panels for workspace tools.
local api = vim.api
local ns = api.nvim_create_namespace 'custom.panel'
local Panel = {}
Panel.__index = Panel

function Panel:map(key, desc, fn)
  vim.keymap.set('n', key, fn, { buffer = self.buf, nowait = true, silent = true, desc = desc })
end

function Panel:close()
  if api.nvim_win_is_valid(self.win) then
    api.nvim_win_close(self.win, true)
  end
end

function Panel:highlight(row, start, finish, group)
  api.nvim_buf_set_extmark(self.buf, ns, row - 1, start, { end_col = finish, hl_group = group, priority = 150 })
end

function Panel:render(lines, row)
  local bo = vim.bo[self.buf]
  bo.modifiable = true
  api.nvim_buf_clear_namespace(self.buf, ns, 0, -1)
  api.nvim_buf_set_lines(self.buf, 0, -1, false, lines)
  bo.modifiable = false
  if row then
    api.nvim_win_set_cursor(self.win, { math.min(row, #lines), 0 })
  end
end

function Panel.open(opts)
  local function layout()
    local cols, rows = vim.o.columns, vim.o.lines - vim.o.cmdheight
    local width = math.max(1, math.min(opts.width or 140, math.floor(cols * 0.92), cols - 2))
    local height = math.max(1, math.min(opts.height or rows, math.floor(rows * 0.82), rows - 2))
    return {
      relative = 'editor',
      width = width,
      height = height,
      row = math.floor((rows - height - 2) / 2),
      col = math.floor((cols - width - 2) / 2),
    }
  end
  local footer = {}
  for _, action in ipairs(opts.actions or {}) do
    table.insert(footer, { ' ' .. action[1] .. ' ', 'Special' })
    table.insert(footer, { action[2] .. ' ', 'FloatFooter' })
  end
  table.insert(footer, { ' q/Esc ', 'Special' })
  table.insert(footer, { 'close ', 'FloatFooter' })
  local self = setmetatable({ buf = api.nvim_create_buf(false, true) }, Panel)
  vim.bo[self.buf].bufhidden = 'wipe'
  vim.bo[self.buf].undolevels = -1
  self:render(opts.lines or {})
  self.win = api.nvim_open_win(
    self.buf,
    true,
    vim.tbl_extend('force', layout(), {
      style = 'minimal',
      border = 'rounded',
      title = { { ' ' .. opts.title .. ' ', 'Title' }, { opts.detail and '· ' .. opts.detail .. ' ' or '', 'Comment' } },
      footer = footer,
    })
  )
  if opts.ft then
    vim.bo[self.buf].filetype = opts.ft
  end
  local wo = vim.wo[self.win]
  wo.wrap, wo.linebreak, wo.cursorline = true, true, true
  wo.scrolloff, wo.list, wo.foldenable = 2, false, false
  for _, key in ipairs { 'q', '<Esc>' } do
    self:map(key, 'Close panel', function()
      self:close()
    end)
  end
  local resize = api.nvim_create_autocmd('VimResized', {
    callback = function()
      if api.nvim_win_is_valid(self.win) then
        api.nvim_win_set_config(self.win, layout())
      end
    end,
  })
  api.nvim_create_autocmd('BufWipeout', {
    buffer = self.buf,
    once = true,
    callback = function()
      api.nvim_del_autocmd(resize)
    end,
  })
  return self
end

function Panel.diff(opts)
  local actions = {}
  if opts.apply then
    table.insert(actions, { 'Enter', 'apply' })
  end
  if #opts.files > 1 then
    table.insert(actions, { '[f / ]f', 'file' })
  end
  local p = Panel.open {
    title = opts.title,
    detail = opts.detail,
    ft = 'diff',
    lines = opts.lines,
    actions = actions,
  }
  for i = 1, opts.notes or 0 do
    p:highlight(i, 0, #opts.lines[i], opts.conflict and 'DiagnosticError' or 'DiagnosticWarn')
  end
  for _, row in ipairs(opts.files) do
    p:highlight(row, 0, #opts.lines[row], 'Directory')
    p:highlight(row + 1, 0, #opts.lines[row + 1], 'Directory')
  end
  if #opts.files > 1 then
    local function jump(direction)
      local current = api.nvim_win_get_cursor(p.win)[1]
      local target = direction == 1 and opts.files[1] or opts.files[#opts.files]
      for _, row in ipairs(opts.files) do
        if direction == 1 and row > current then
          target = row
          break
        elseif direction == -1 and row < current then
          target = row
        end
      end
      api.nvim_win_set_cursor(p.win, { target, 0 })
      vim.cmd 'normal! zt'
    end
    p:map(']f', 'Next file', function()
      jump(1)
    end)
    p:map('[f', 'Previous file', function()
      jump(-1)
    end)
  end
  if opts.apply then
    p:map('<CR>', 'Apply changes', function()
      opts.apply(p)
    end)
  end
  return p
end

return Panel
