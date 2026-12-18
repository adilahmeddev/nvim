local api = vim.api
local W = require "refactoring.workspace"
local M = {}

-- Parse fields in declaration context so the language's highlight query can
-- distinguish parameters from types even while the user edits a single row.
local function highlighter(sig)
  local lang = sig.d.lang
  local query = vim.treesitter.query.get(lang, "highlights")
  local prefix = sig.d.src:sub(W.start(sig.outer) + 1, W.start(sig.params) + 1):gsub("\n", " ")
  return function(text)
    local fallback = { { 0, #text, "Identifier" } }
    if not query then return fallback end
    local spans = {}
    local src = prefix .. text .. ") {}"
    local tree = vim.treesitter.get_string_parser(src, lang):parse()[1]
    for id, node in query:iter_captures(tree:root(), src) do
      local _, first, _, last = node:range()
      if first >= #prefix and last <= #prefix + #text and last > first then
        table.insert(spans, { first - #prefix, last - #prefix, "@" .. query.captures[id] .. "." .. lang })
      end
    end
    return #spans > 0 and spans or fallback
  end
end

function M.open(sig, preview)
  local highlight = highlighter(sig)
  local args, returns = {}, sig.returns
  for i, a in ipairs(sig.args) do
    args[i] = { index = i, raw = a.raw, locked = a.locked }
  end
  local panel = require("custom.panel").open {
    title = "Change Signature",
    detail = sig.d:text(sig.id) .. " · " .. sig.d.lang,
    ft = "refactor_signature",
    width = 86,
    height = math.max(7, #args + 4),
    actions = {
      { "Enter", "preview" },
      { "e", "edit" },
      { "a", "add" },
      { "d", "remove" },
      { "J/K", "move" },
      { "u", "undo" },
    },
  }
  local function row()
    return api.nvim_win_get_cursor(panel.win)[1]
  end
  local undo = {}
  local function save()
    table.insert(undo, { args = vim.deepcopy(args), returns = returns, row = row() })
  end
  local function render(selected)
    local lines = {}
    for i, a in ipairs(args) do
      local label = a.locked and "fixed" or not a.index and "new" or tostring(i)
      lines[i] = ("  %-7s%s%s"):format(label, a.raw:gsub("\n", " "), a.expr and "  ⇒  " .. a.expr or "")
    end
    table.insert(lines, "  Return " .. (returns ~= "" and returns:gsub("\n", " ") or "—"))
    panel:render(lines, selected)
    for i, a in ipairs(args) do
      panel:highlight(i, 2, 8, a.locked and "Comment" or a.index and "Number" or "Added")
      local raw = a.raw:gsub("\n", " ")
      for _, span in ipairs(highlight(raw)) do
        panel:highlight(i, 9 + span[1], 9 + span[2], span[3])
      end
      if a.expr then
        panel:highlight(i, 9 + #raw, #lines[i] - #a.expr, "Operator")
        panel:highlight(i, #lines[i] - #a.expr, #lines[i], "Constant")
      end
    end
    panel:highlight(#lines, 2, 8, "Keyword")
    panel:highlight(#lines, 9, #lines[#lines], "Type")
  end
  local function input(prompt, default, hl, done)
    vim.ui.input({ prompt = prompt, default = default:gsub("\n", " "), highlight = hl }, function(value)
      if value and api.nvim_win_is_valid(panel.win) then done(vim.trim(value)) end
    end)
  end
  local function edit(i, add)
    local arg = args[i]
    if not add and not arg then
      return input("Return type", returns, function(text)
        return { { 0, #text, "Type" } }
      end, function(value)
        save()
        returns = value
        render(i)
      end)
    end
    if not add and arg.locked then return end
    input(add and "New parameter" or "Edit parameter", add and "" or arg.raw, highlight, function(raw)
      if raw == "" then return end
      if not add and arg.index then
        save()
        arg.raw = raw
        return render(i)
      end
      input("Expression at call sites", add and "" or arg.expr, nil, function(expr)
        if expr == "" then return end
        save()
        if add then table.insert(args, i, {}) end
        args[i].raw, args[i].expr = raw, expr
        render(i)
      end)
    end)
  end
  local function move(step)
    local i = row()
    local j = i + step
    if args[i] and args[j] and not args[i].locked and not args[j].locked then
      save()
      args[i], args[j] = args[j], args[i]
      render(j)
    end
  end
  panel:map("u", "Undo signature edit", function()
    local previous = table.remove(undo)
    if previous then
      args, returns = previous.args, previous.returns
      render(previous.row)
    end
  end)
  panel:map("J", "Move parameter down", function()
    move(1)
  end)
  panel:map("K", "Move parameter up", function()
    move(-1)
  end)
  panel:map("e", "Edit field", function()
    edit(row(), false)
  end)
  panel:map("a", "Add parameter", function()
    edit(math.min(row() + 1, #args + 1), true)
  end)
  panel:map("d", "Remove parameter", function()
    local i = row()
    if not args[i] or args[i].locked then return end
    save()
    table.remove(args, i)
    render(i)
  end)
  panel:map("<CR>", "Preview signature", function()
    preview(panel, args, returns)
  end)
  render(1)
  return panel
end

return M
