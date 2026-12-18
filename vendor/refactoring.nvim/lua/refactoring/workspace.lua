local M = {}
local api = vim.api
function M.start(n)
  return select(3, n:start())
end
function M.stop(n)
  return select(3, n:end_())
end
function M.ancestor(node, kinds)
  while node and not vim.tbl_contains(kinds, node:type()) do
    node = node:parent()
  end
  return node
end
function M.child(n, kinds)
  if not n then return end
  for c in n:iter_children() do
    if vim.tbl_contains(kinds, c:type()) then return c end
  end
end
function M.walk(n, fn)
  if fn(n) == false then return end
  for c in n:iter_children() do
    if c:named() then M.walk(c, fn) end
  end
end
function M.guard(fn)
  return function(...)
    local ok, err = pcall(fn, ...)
    if not ok then vim.notify(tostring(err), vim.log.levels.WARN, { title = "Refactoring" }) end
  end
end
function M.source(buf)
  return table.concat(api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
end
function M.document(src, lang)
  local d = { src = src, lang = lang, root = vim.treesitter.get_string_parser(src, lang):parse()[1]:root(), edits = {} }
  function d:text(node)
    return node and vim.treesitter.get_node_text(node, self.src) or ""
  end
  function d:add(a, b, value)
    assert(a <= b and a >= 0 and b <= #self.src, "Invalid edit range")
    for _, e in ipairs(self.edits) do
      if a == e[1] and b == e[2] and value == e[3] then return end
      assert(a >= e[2] or b <= e[1], "Overlapping edits require a manual change")
    end
    table.insert(self.edits, { a, b, value })
  end
  function d:replace(n, value)
    self:add(M.start(n), M.stop(n), value)
  end
  function d:result()
    table.sort(self.edits, function(a, b)
      return a[1] > b[1] or a[1] == b[1] and a[2] > b[2]
    end)
    local out = self.src
    for _, e in ipairs(self.edits) do
      out = out:sub(1, e[1]) .. e[3] .. out:sub(e[2] + 1)
    end
    return out
  end
  return d
end
function M.new()
  local self = setmetatable({ docs = {}, notes = {}, buf = api.nvim_get_current_buf() }, { __index = M })
  self.client = assert(
    vim.lsp.get_clients({ bufnr = self.buf, method = "textDocument/references" })[1],
    "A server with workspace references is required"
  )
  self.encoding = self.client.offset_encoding
  self.doc = self:load(vim.uri_from_bufnr(self.buf))
  local row, col = unpack(api.nvim_win_get_cursor(0))
  self.node = self.doc.root:named_descendant_for_range(row - 1, col, row - 1, col)
  return self
end
function M:load(uri)
  if self.docs[uri] then return self.docs[uri] end
  assert(uri:match "^file:", "Only local file references can be edited")
  local buf = vim.uri_to_bufnr(uri)
  if not api.nvim_buf_is_loaded(buf) then vim.fn.bufload(buf) end
  local lang = vim.treesitter.language.get_lang(vim.bo[buf].filetype)
  local doc = M.document(M.source(buf), lang)
  doc.uri, doc.buf, doc.path, doc.tick = uri, buf, api.nvim_buf_get_name(buf), api.nvim_buf_get_changedtick(buf)
  self.docs[uri] = doc
  return doc
end
function M:position(d, n)
  local row, col = n:start()
  local line = api.nvim_buf_get_lines(d.buf, row, row + 1, false)[1]
  return { line = row, character = vim.str_utfindex(line, self.encoding, col, false) }
end
function M:resolve(location)
  local d = self:load(location.uri or location.targetUri)
  local p = (location.range or location.targetSelectionRange).start
  local line = api.nvim_buf_get_lines(d.buf, p.line, p.line + 1, false)[1]
  local c = vim.str_byteindex(line, self.encoding, p.character, false)
  return d, d.root:named_descendant_for_range(p.line, c, p.line, c)
end
function M:request(d, node, method, extra)
  local params = { textDocument = { uri = d.uri }, position = self:position(d, node) }
  local reply, err =
    self.client:request_sync("textDocument/" .. method, vim.tbl_extend("force", params, extra or {}), 6000, d.buf)
  assert(
    reply and not reply.err,
    "Server could not check " .. method .. ": " .. vim.inspect(err or (reply and reply.err))
  )
  local result = reply.result
  assert(result or method ~= "references", "No reference response. Refusing to edit.")
  if not result or result == vim.NIL then return {} end
  return result.uri and { result } or result
end
function M:refs(d, n)
  return self:request(d, n, "references", { context = { includeDeclaration = true } })
end
function M.attached(n)
  while
    n:parent()
    and vim.tbl_contains(
      { "decorated_definition", "export_statement", "local_declaration", "lexical_declaration" },
      n:parent():type()
    )
  do
    n = n:parent()
  end
  local first = n
  while first:prev_named_sibling() do
    local prev = first:prev_named_sibling()
    if
      not (prev:type():find "comment" or prev:type():find "attribute" or prev:type() == "decorator")
      or first:start() > prev:end_() + 1
    then
      break
    end
    first = prev
  end
  return M.start(first), M.stop(n)
end
function M.remove(d, a, b)
  local prefix = d.src:sub(1, a):match "[^\n]*$"
  local rest = d.src:sub(b + 1)
  if prefix:match "^%s*$" and rest:match "^;?[ \t]*\n" then
    a = a - #prefix
    b = b + #rest:match "^;?[ \t]*\n[ \t]*\n?"
    if d.src:sub(b + 1, b + 1) ~= "\n" and rest:match "^;?[ \t]*\n[ \t]*%S" then
      b = b - #rest:match "^;?[ \t]*\n([ \t]*)"
    end
  elseif prefix:match "^%s*$" and rest:match "^;?%s*$" then
    a = math.max(0, a - #prefix - 1)
    b = #d.src
  end
  d:add(a, b, "")
end
function M:server_action(node, pattern)
  if not self.client:supports_method("textDocument/codeAction", self.buf) then return false end
  local pos = self:position(self.doc, node)
  local actions = self:request(
    self.doc,
    node,
    "codeAction",
    { range = { start = pos, ["end"] = pos }, context = { diagnostics = {} } }
  )
  for _, a in ipairs(actions) do
    if a.title:lower():match(pattern) and not a.disabled then
      if not a.edit and a.data and self.client:supports_method "codeAction/resolve" then
        local resp = self.client:request_sync("codeAction/resolve", a, 4000, self.buf)
        a = resp and resp.result or a
      end
      if a.edit and not a.command then
        local function import(uri, edits)
          local d = self:load(uri)
          local function offset(p)
            local line = api.nvim_buf_get_lines(d.buf, p.line, p.line + 1, false)[1]
            if not line then return #d.src end
            local total = 0
            for _, s in ipairs(api.nvim_buf_get_lines(d.buf, 0, p.line, false)) do
              total = total + #s + 1
            end
            return total + vim.str_byteindex(line, self.encoding, p.character, false)
          end
          for _, e in ipairs(edits) do
            d:add(offset(e.range.start), offset(e.range["end"]), e.newText)
          end
        end
        for uri, edits in pairs(a.edit.changes or {}) do
          import(uri, edits)
        end
        for _, change in ipairs(a.edit.documentChanges or {}) do
          assert(change.textDocument, "Server action requires a file operation")
          import(change.textDocument.uri, change.edits)
        end
        return true
      end
    end
  end
  return false
end
function M:changes()
  local files = {}
  for _, d in pairs(self.docs) do
    if #d.edits > 0 then
      d.after = d:result()
      if d.after ~= d.src then table.insert(files, d) end
    end
  end
  table.sort(files, function(a, b)
    return a.path < b.path
  end)
  return files
end
-- Only accept document-local import edits. Backend commands can write files
-- themselves, so they are intentionally left to the regular LSP code action.
local function organize(client, d)
  if not client:supports_method("textDocument/codeAction", d.buf) then return end
  local pos = { line = 0, character = 0 }
  local params = {
    textDocument = { uri = d.uri },
    range = { start = pos, ["end"] = pos },
    context = { only = { "source.organizeImports" }, diagnostics = {} },
  }
  local reply = client:request_sync("textDocument/codeAction", params, 2000, d.buf)
  for _, action in ipairs(reply and reply.result or {}) do
    if action.kind == "source.organizeImports" and not action.disabled then
      if action.data and not action.edit and client:supports_method "codeAction/resolve" then
        local resolved = client:request_sync("codeAction/resolve", action, 2000, d.buf)
        action = resolved and resolved.result or action
      end
      local edit = action.edit or {}
      local changes = edit.changes and edit.changes[d.uri]
      for _, change in ipairs(edit.documentChanges or {}) do
        if change.textDocument and change.textDocument.uri == d.uri then changes = change.edits end
      end
      if changes and #changes > 0 then
        vim.cmd "undojoin"
        vim.lsp.util.apply_text_edits(changes, d.buf, client.offset_encoding)
      end
      break
    end
  end
end
function M:apply(files)
  assert(not self.conflict, "Resolve conflicts first")
  for _, d in ipairs(files) do
    assert(
      api.nvim_buf_get_changedtick(d.buf) == d.tick and vim.bo[d.buf].modifiable and not vim.bo[d.buf].readonly,
      "File changed or read-only: " .. d.path
    )
  end
  local qf = {}
  for _, d in ipairs(files) do
    vim.bo[d.buf].buflisted = true
    api.nvim_buf_set_lines(d.buf, 0, -1, false, vim.split(d.after, "\n"))
    local first = d.edits[#d.edits][1]
    local _, row = d.src:sub(1, first):gsub("\n", "")
    table.insert(qf, { bufnr = d.buf, lnum = row + 1, text = self.title })
  end
  -- Finish the workspace edit before yielding to formatters.
  for _, d in ipairs(files) do
    if self.organize then
      local ok, err = pcall(api.nvim_buf_call, d.buf, function()
        organize(self.client, d)
      end)
      if not ok then vim.notify(tostring(err), vim.log.levels.WARN) end
    end
    if self.format then
      api.nvim_buf_call(d.buf, function()
        require("conform").format { bufnr = d.buf, async = false, timeout_ms = 4000, undojoin = true, lsp_format = "fallback" }
      end)
    end
  end
  vim.fn.setqflist({}, " ", { title = self.title, items = qf })
  api.nvim_exec_autocmds("User", { pattern = "RefactoringApplied", data = { title = self.title } })
end
function M:preview(title)
  self.title = title
  local files = self:changes()
  local lines, headers = {}, {}
  for _, note in ipairs(self.notes) do
    vim.list_extend(lines, vim.split(note, "\n"))
  end
  local notes = #lines
  for _, d in ipairs(files) do
    table.insert(headers, #lines + 1)
    local path = vim.fn.fnamemodify(d.path, ":.")
    table.insert(lines, "--- " .. path)
    table.insert(lines, "+++ " .. path)
    vim.list_extend(lines, vim.split(vim.text.diff(d.src .. "\n", d.after .. "\n", { ctxlen = 3 }), "\n"))
  end
  if #files == 0 then table.insert(lines, "No changes") end
  local function apply(panel)
    local function accept()
      panel:close()
      self:apply(files)
    end
    if self.widen then
      vim.ui.select({ "Cancel", "Widen and apply" }, { prompt = "Widen visibility as shown?" }, M.guard(function(_, i)
        if i == 2 and api.nvim_win_is_valid(panel.win) then accept() end
      end))
    else
      accept()
    end
  end
  return require("custom.panel").diff {
    title = self.conflict and title .. " · Conflict" or title,
    detail = ("%d file%s"):format(#files, #files == 1 and "" or "s"),
    lines = lines,
    files = headers,
    notes = notes,
    conflict = self.conflict,
    apply = not self.conflict and #files > 0 and M.guard(apply) or nil,
  }
end
return M
