-- Local addition for grouped Find Usages.
local M = {}
local imports = {
  import_statement = true,
  import_declaration = true,
  import_header = true,
  import_from_statement = true,
  use_declaration = true,
  using_declaration = true,
  preproc_include = true,
}
local function syntax(item)
  local buf = item.buf
  local src, lang
  if buf and vim.api.nvim_buf_is_loaded(buf) then
    src = buf
    lang = vim.treesitter.language.get_lang(vim.bo[buf].filetype)
  else
    lang = vim.treesitter.language.get_lang(vim.filetype.match({ filename = item.filename }) or "")
    src = table.concat(vim.fn.readfile(item.filename), "\n")
  end
  local parser = type(src) == "number" and vim.treesitter.get_parser(src, lang)
    or vim.treesitter.get_string_parser(src, lang)
  local r, c = item.pos[1] - 1, item.pos[2]
  local node = parser:parse()[1]:root():named_descendant_for_range(r, c, r, c)
  while node do
    if imports[node:type()] then
      return "Import"
    end
    if node:type() == "variable_declaration" and vim.treesitter.get_node_text(node, src):find("@import%(") then
      return "Import"
    end
    node = node:parent()
  end
  return "Unclassified"
end
function M.render(section)
  local items = section.usages
  if not items then
    return
  end
  local kind = ({ [1] = "Write", [2] = "Read" })[section.usage_filter]
  if kind then
    items = vim.tbl_filter(function(i)
      return i.usage == kind
    end, items)
  end
  local config = vim.tbl_extend("force", {}, section.section)
  if section.group_usages then
    config.groups = { { fields = { "usage" }, format = "{usage:Title} {count:Number}" }, unpack(config.groups) }
  end
  section.items = items
  section.node = require("trouble.tree").build(items, config)
  section:update()
end
function M.cycle(view)
  for _, s in ipairs(view.sections) do
    if s.usages then
      s.usage_filter = ((s.usage_filter or 0) + 1) % 3
      M.render(s)
    end
  end
end
function M.classify(section, items, main)
  section.usages = items
  local pending = false
  local function update()
    if pending then
      return
    end
    pending = true
    vim.defer_fn(function()
      pending = false
      if section.usages == items then
        M.render(section)
      end
    end, 25)
  end
  local groups, clients = {}, {}
  for _, i in ipairs(items) do
    i.usage = "Unclassified"
    local loc = i.item.location
    local key = i.item.client_id .. loc.uri
    groups[key] = groups[key] or {}
    table.insert(groups[key], i)
    clients[i.item.client_id] = vim.lsp.get_client_by_id(i.item.client_id)
  end
  for _, client in pairs(clients) do
    if client:supports_method("textDocument/definition", main.buf) and vim.api.nvim_win_is_valid(main.win) then
      local params = vim.lsp.util.make_position_params(main.win, client.offset_encoding)
      client:request("textDocument/definition", params, function(_, defs)
        if not defs then
          return
        end
        for _, d in ipairs(defs.uri and { defs } or defs) do
          for _, i in ipairs(groups[client.id .. (d.uri or d.targetUri)] or {}) do
            if vim.deep_equal(i.item.location.range.start, (d.range or d.targetSelectionRange).start) then
              i.usage = "Declaration"
            end
          end
        end
        update()
      end, main.buf)
    end
  end
  for _, list in pairs(groups) do
    vim.schedule(function()
      if section.usages ~= items then
        return
      end
      local first = list[1]
      local client = clients[first.item.client_id]
      local location = first.item.location
      for _, item in ipairs(list) do
        local ok, kind = pcall(syntax, item)
        if ok then
          section.group_usages = true
          if item.usage ~= "Declaration" then
            item.usage = kind
          end
        end
      end
      if client and client:supports_method("textDocument/documentHighlight", main.buf) then
        section.group_usages = true
        client:request(
          "textDocument/documentHighlight",
          { textDocument = { uri = location.uri }, position = location.range.start },
          function(_, result)
            for _, h in ipairs(result or {}) do
              for _, i in ipairs(list) do
                if i.usage == "Unclassified" and vim.deep_equal(i.item.location.range.start, h.range.start) then
                  i.usage = ({ [2] = "Read", [3] = "Write" })[h.kind] or i.usage
                end
              end
            end
            update()
          end,
          first.buf or main.buf
        )
      end
      update()
    end)
  end
end
return M
