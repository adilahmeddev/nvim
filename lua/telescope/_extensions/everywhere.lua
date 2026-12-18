local M = {}
local filters = { 'All', 'Files', 'Classes', 'Symbols', 'Actions' }
local ns = vim.api.nvim_create_namespace 'everywhere'
local kinds = { Recent = 'Comment', Files = 'Directory', Classes = 'Type', Symbols = 'Function', Actions = 'Special' }
local function display(entry)
  local item = entry.value
  return ('[%-7s] %s'):format(item.kind, item.label), { { { 0, 9 }, kinds[item.kind] } }
end
local classes = { [5] = true, [10] = true, [11] = true, [23] = true }
local function symbols(list, results, encoding)
  for _, s in ipairs(results or {}) do
    local loc = s.location
    if loc and loc.range then
      table.insert(list, {
        kind = classes[s.kind] and 'Classes' or 'Symbols',
        label = s.name,
        filename = vim.uri_to_fname(loc.uri),
        lnum = loc.range.start.line + 1,
        location = loc,
        encoding = encoding,
      })
    end
  end
end
function M.collect(data, prompt, filter)
  local rows, seen = {}, {}
  local function add(item)
    local kind = item.kind == 'Recent' and 'Files' or item.kind
    if filter ~= 'All' and filter ~= kind then
      return
    end
    if prompt ~= '' and #vim.fn.matchfuzzy({ item.label }, prompt) == 0 then
      return
    end
    if kind == 'Files' then
      if seen[item.filename] then
        return
      end
      seen[item.filename] = true
    end
    table.insert(rows, { value = item, ordinal = item.label, display = display, filename = item.filename, lnum = item.lnum or 1, col = 1 })
  end
  for _, v in ipairs(data.recent) do
    add(v)
  end
  if prompt == '' then
    return rows
  end
  for _, v in ipairs(data.files) do
    add(v)
  end
  for _, kind in ipairs { 'Classes', 'Symbols' } do
    for _, v in ipairs(data.symbols) do
      if v.kind == kind then
        add(v)
      end
    end
  end
  for _, v in ipairs(data.actions) do
    add(v)
  end
  return rows
end
local function open()
  local pickers, finders = require 'telescope.pickers', require 'telescope.finders'
  local actions = require 'telescope.actions'
  local state = require 'telescope.actions.state'
  local root = require('custom.project').root()
  local buf = vim.api.nvim_get_current_buf()
  local data = { recent = {}, files = {}, actions = {}, symbols = {} }
  local index, query, token, picker = 1, nil, 0, nil
  for _, file in ipairs(vim.v.oldfiles) do
    local rel = vim.fs.relpath(root, file)
    if rel and vim.fn.filereadable(file) == 1 then
      table.insert(data.recent, { kind = 'Recent', filename = vim.fs.normalize(file), label = rel })
    end
  end
  for _, name in ipairs(vim.fn.getcompletion('', 'command')) do
    table.insert(data.actions, { kind = 'Actions', label = name, command = name })
  end
  for _, map in ipairs(vim.list_extend(vim.api.nvim_get_keymap 'n', vim.api.nvim_buf_get_keymap(buf, 'n'))) do
    if map.desc then
      table.insert(data.actions, { kind = 'Actions', description = map.desc, label = map.desc .. '  ' .. map.lhs, keys = map.lhs })
    end
  end
  local function refresh()
    if picker.prompt_bufnr and vim.api.nvim_buf_is_valid(picker.prompt_bufnr) then
      picker:refresh(nil, { reset_prompt = false })
    end
  end
  local finder = finders.new_dynamic {
    fn = function(prompt)
      if query ~= prompt then
        query = prompt
        token = token + 1
        local generation = token
        data.symbols = {}
        if prompt ~= '' then
          vim.defer_fn(function()
            if generation ~= token or not vim.api.nvim_buf_is_valid(buf) then
              return
            end
            for _, client in ipairs(vim.lsp.get_clients { bufnr = buf, method = 'workspace/symbol' }) do
              client:request('workspace/symbol', { query = prompt }, function(_, results)
                if generation ~= token then
                  return
                end
                symbols(data.symbols, results, client.offset_encoding)
                refresh()
              end, buf)
            end
          end, 80)
        end
      end
      return M.collect(data, prompt, filters[index])
    end,
    entry_maker = function(row)
      return row
    end,
  }
  local previewers = require 'telescope.previewers'
  local preview = previewers.new_buffer_previewer {
    define_preview = function(self, entry)
      if not entry.filename then
        local item, preview_buf = entry.value, self.state.bufnr
        local heading = item.command and 'Command' or 'Key mapping'
        local action = item.command and ':' .. item.command or item.keys
        vim.api.nvim_buf_set_lines(preview_buf, 0, -1, false, { heading, '', action, '', item.description or '' })
        vim.hl.range(preview_buf, ns, 'Title', { 0, 0 }, { 0, #heading })
        vim.hl.range(preview_buf, ns, item.command and 'Function' or 'Special', { 2, 0 }, { 2, #action })
        return
      end
      local win = self.state.winid
      previewers.buffer_previewer_maker(entry.filename, self.state.bufnr, {
        callback = function(buf)
          if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == buf then
            vim.api.nvim_win_set_cursor(win, { math.min(entry.lnum, vim.api.nvim_buf_line_count(buf)), 0 })
            vim.api.nvim_win_call(win, function()
              vim.cmd 'normal! zz'
            end)
          end
        end,
      })
    end,
  }
  picker = pickers.new({ sorting_strategy = 'ascending' }, {
    prompt_title = 'Search Everywhere · All',
    finder = finder,
    previewer = preview,
    attach_mappings = function(prompt_buf, map)
      local function cycle(step)
        index = (index - 1 + step) % #filters + 1
        picker.prompt_border:change_title('Search Everywhere · ' .. filters[index])
        refresh()
      end
      for _, mode in ipairs { 'n', 'i' } do
        map(mode, '<Tab>', function()
          cycle(1)
        end)
        map(mode, '<S-Tab>', function()
          cycle(-1)
        end)
      end
      actions.select_default:replace(function()
        local selected = state.get_selected_entry()
        if not selected then
          return
        end
        local item = selected.value
        actions.close(prompt_buf)
        if item.location then
          vim.lsp.util.show_document(item.location, item.encoding, { focus = true })
        elseif item.filename then
          vim.cmd.edit(vim.fn.fnameescape(item.filename))
        elseif item.command then
          vim.cmd(item.command)
        else
          vim.api.nvim_feedkeys(vim.keycode(item.keys), 'm', false)
        end
      end)
      return true
    end,
  })
  vim.system(
    { 'rg', '--files', '--hidden', '-g', '!.git' },
    { cwd = root, text = true },
    vim.schedule_wrap(function(r)
      for rel in (r.stdout or ''):gmatch '[^\r\n]+' do
        table.insert(data.files, { kind = 'Files', filename = vim.fs.normalize(root .. '/' .. rel), label = rel })
      end
      refresh()
    end)
  )
  picker:find()
end
return require('telescope').register_extension { exports = { everywhere = open, collect = M.collect } }
