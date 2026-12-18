-- Zig edits are calculated on one immutable syntax tree. Validate before changing the buffer.
local M = {}
local api = vim.api
local ts = vim.treesitter
local function visit(node, fn)
  if fn(node) == false then return end
  for child in node:iter_children() do
    if child:named() then visit(child, fn) end
  end
end
local function ancestor(n, kind)
  while n and n:type() ~= kind do
    n = n:parent()
  end
  return n
end
local function start(n)
  return select(3, n:start())
end
local function finish(n)
  return select(3, n:end_())
end
local unknown = '@compileError("TODO: fill in the Zig type")'
local function hover(buf, n)
  local client = vim.lsp.get_clients({ bufnr = buf, name = "zls", method = "textDocument/hover" })[1]
  if not client then return unknown end
  local r, c = n:start()
  local line = api.nvim_buf_get_lines(buf, r, r + 1, false)[1]
  local reply = client:request_sync(
    "textDocument/hover",
    {
      textDocument = vim.lsp.util.make_text_document_params(buf),
      position = { line = r, character = vim.str_utfindex(line, client.offset_encoding, c, false) },
    },
    1500,
    buf
  )
  local contents = reply and reply.result and reply.result.contents
  local value = type(contents) == "table" and contents.value or contents
  if type(value) ~= "string" then return unknown end
  local ty = value:match "\n%(([^\n]+)%)\n" or value:match "[%w_]+:%s*([^\n=;]+)"
  return ty and vim.trim(ty) or unknown
end
function M.transform(src, a, b, action, name, gettype)
  local root = ts.get_string_parser(src, "zig"):parse()[1]:root()
  local function point(offset)
    local prefix = src:sub(1, offset)
    local _, rows = prefix:gsub("\n", "")
    return rows, #prefix:match "[^\n]*$"
  end
  local sr, sc = point(a)
  local er, ec = point(b)
  local node = root:named_descendant_for_range(sr, sc, er, ec)
  local function text(n)
    return ts.get_node_text(n, src)
  end
  local function replace(first, last, value)
    return src:sub(1, first) .. value .. src:sub(last + 1)
  end
  if action:match "^inline" and node:type() == "identifier" then
    a, b = start(node), finish(node)
  end
  local fn = ancestor(node, "function_declaration")
  local block = ancestor(node, "block")
  local selected = src:sub(a + 1, b)
  if action:match "^print" and node:type() == "identifier" then selected = text(node) end
  local cur = node
  while cur do
    assert(
      not text(cur):match "^comptime%f[%W]" and not text(cur):match "^inline%s+for",
      "Comptime selection is unsupported"
    )
    cur = cur:parent()
  end
  if action == "cleanup" then return (src:gsub("[ \t]*std%.debug%.print%([^\n]-; // refactoring%.nvim\n?", "")) end
  assert(fn and block, "Select code inside a function")
  local stmt = node
  if node == block then
    for child in node:iter_children() do
      if child:named() and start(child) >= a then
        stmt = child
        break
      end
    end
  end
  while stmt:parent() and stmt:parent() ~= block do
    stmt = stmt:parent()
  end
  if action:match "^print" then
    local label = text(fn:field("name")[1]) .. ":" .. (node:start() + 1)
    local value = action == "print_loc" and "" or selected
    if action == "print_var" and node:type() == "identifier" then value = text(node) end
    local line = 'std.debug.print("'
      .. label
      .. (value == "" and "" or " {any}")
      .. '\\n", .{'
      .. value
      .. "}); // refactoring.nvim\n"
    if stmt:type() == "variable_declaration" and text(stmt:named_child(0)) == value then
      return replace(finish(stmt), finish(stmt), "\n" .. line)
    end
    return replace(start(stmt), start(stmt), line)
  end
  if action == "extract_var" then
    assert(text(node) == selected, "Select a complete expression")
    local matches = {}
    visit(block, function(n)
      if n ~= block and n:type() == "block" then return false end
      if n:type() == node:type() and text(n) == selected then
        table.insert(matches, n)
        return false
      end
    end)
    for i = #matches, 1, -1 do
      local n = matches[i]
      src = replace(start(n), finish(n), name)
    end
    stmt = matches[1]
    while stmt:parent() ~= block do
      stmt = stmt:parent()
    end
    return replace(start(stmt), start(stmt), "const " .. name .. " = " .. selected .. ";\n")
  end
  if action == "inline_var" then
    assert(node:type() == "identifier", "Place cursor on an identifier")
    local id = text(node)
    local decl, init, refs
    refs = {}
    visit(block, function(n)
      if n:type() == "variable_declaration" and text(n:named_child(0)) == id then
        assert(not decl and text(n):match "^%a+%s+[%w_]+", "Cannot inline a reassigned variable")
        decl = n
        init = text(n:named_child(n:named_child_count() - 1))
        return false
      end
      if decl and n:type() == "identifier" and text(n) == id then
        assert(not src:sub(finish(n) + 1):match "^%s*[%+%-%*/]?=[^=]", "Cannot inline a reassigned variable")
        table.insert(refs, n)
      end
    end)
    assert(decl and init, "Place cursor on a local binding")
    for i = #refs, 1, -1 do
      src = replace(start(refs[i]), finish(refs[i]), "(" .. init .. ")")
    end
    return replace(start(decl), finish(decl), "")
  end
  if action == "inline_func" then
    local call = assert(ancestor(node, "call_expression"), "Select a call")
    local callee = text(call:field("function")[1])
    local decl
    visit(root, function(n)
      if n:type() == "function_declaration" and text(n:field("name")[1]) == callee then decl = n end
    end)
    assert(decl, "No local definition")
    local body = decl:field("body")[1]
    local expr = text(body):match "^%{%s*return%s+(.+);%s*%}$"
    assert(expr and body:named_child_count() == 1, "Only single-return functions can be inlined")
    local args = call:field("arguments")[1]
    local substitutions = {}
    visit(decl, function(n)
      if n:type() == "parameters" then
        for i = 0, n:named_child_count() - 1 do
          substitutions[text(n:named_child(i):field("name")[1])] = "(" .. text(args:named_child(i)) .. ")"
        end
        return false
      end
    end)
    return replace(start(call), finish(call), "(" .. expr:gsub("[%a_][%w_]*", substitutions) .. ")")
  end
  assert(not selected:find "comptime" and not selected:find "inline%s+for", "Comptime selection is unsupported")
  local inputs, params, outputs, seen = {}, {}, {}, {}
  local reads, after = {}, {}
  visit(fn, function(n)
    if n:type() ~= "identifier" then return end
    if start(n) >= a and finish(n) <= b then
      reads[text(n)] = true
    elseif start(n) >= b then
      after[text(n)] = true
    end
  end)

  visit(fn, function(n)
    if n:type() ~= "parameter" and n:type() ~= "variable_declaration" then return end
    local key = n:field("name")[1] or n:named_child(0)
    if not key then return end
    local id = text(key)
    if start(key) < a and reads[id] and not seen[id] then
      table.insert(inputs, id)
      table.insert(params, id .. ": " .. gettype(key))
      seen[id] = true
    elseif start(key) >= a and start(key) < b and after[id] then
      table.insert(outputs, key)
    end
  end)
  assert(#outputs <= 1, "Multiple return values require a manual refactor")
  local throwing = selected:find "%f[%w]try%f[%W]"
  local call = (throwing and "try " or "") .. name .. "(" .. table.concat(inputs, ", ") .. ")"
  local result = "void"
  if outputs[1] then
    local id = text(outputs[1])
    result = gettype(outputs[1])
    selected = selected .. "\nreturn " .. id .. ";"
    call = "const " .. id .. " = " .. call .. ";"
  elseif selected:match ";%s*$" then
    call = call .. ";"
  else
    selected = "return " .. selected .. ";"
    result = unknown
  end
  local definition = "fn "
    .. name
    .. "("
    .. table.concat(params, ", ")
    .. ") "
    .. (throwing and "!" or "")
    .. result
    .. " {\n"
    .. selected
    .. "\n}\n\n"
  src = replace(a, b, call)
  return replace(start(fn), start(fn), definition)
end
function M.apply(action, mode)
  local buf = api.nvim_get_current_buf()
  local src = table.concat(api.nvim_buf_get_lines(buf, 0, -1, false), "\n") .. "\n"
  local function offset(mark)
    local r, c = unpack(api.nvim_buf_get_mark(buf, mark))
    local line = api.nvim_buf_get_lines(buf, r - 1, r, false)[1]
    if mode == "V" then c = mark == "[" and 0 or #line - 1 end
    return #table.concat(api.nvim_buf_get_lines(buf, 0, r - 1, false), "\n") + (r > 1 and 1 or 0) + c
  end
  local a, b = offset "[", offset "]" + 1
  local chunk = src:sub(a + 1, b)
  a = a + #chunk:match "^%s*"
  b = b - #chunk:match "%s*$"
  local tick = api.nvim_buf_get_changedtick(buf)
  local function apply(name)
    if not api.nvim_buf_is_valid(buf) or api.nvim_buf_get_changedtick(buf) ~= tick then
      return vim.notify("Source changed during refactoring", vim.log.levels.WARN)
    end
    local ok, out = pcall(M.transform, src, a, b, action, name, function(n)
      return hover(buf, n)
    end)
    if not ok then return vim.notify(out, vim.log.levels.WARN) end
    local cwd = vim.fs.root(buf, "build.zig") or vim.uv.cwd()
    for _, cmd in ipairs { { "zig", "fmt", "--stdin" }, { "zig", "ast-check" } } do
      local r = vim.system(cmd, { cwd = cwd, stdin = out, text = true }):wait()
      if r.code ~= 0 then return vim.notify(r.stderr, vim.log.levels.ERROR) end
      if cmd[2] == "fmt" then out = r.stdout end
    end
    api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(out:gsub("\n$", ""), "\n"))
    api.nvim_exec_autocmds("User", { pattern = "RefactoringApplied" })
  end
  if not action:find "extract" then return apply() end
  vim.ui.input({ prompt = action == "extract_var" and "Variable name" or "Function name" }, function(name)
    if name and name:match "^[_%a][_%w]*$" then apply(name) end
  end)
end
return M
