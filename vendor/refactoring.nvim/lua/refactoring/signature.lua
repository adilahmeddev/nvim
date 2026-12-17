local W = require "refactoring.workspace"
local M = {}
local funcs = {
  "function_declaration",
  "method_declaration",
  "function_definition",
  "function_item",
  "function_signature_item",
  "method_definition",
  "function_declarator",
  "method_signature",
}
local calls = { "call_expression", "function_call", "call" }
local params = { "parameters", "formal_parameters", "parameter_list", "function_value_parameters" }
local function identifier(n)
  return n:field("name")[1]
    or n:field("pattern")[1]
    or n:field("declarator")[1]
    or W.child(n, { "identifier", "simple_identifier", "field_identifier" })
    or n
end
local function list(d, node)
  local parts = {}
  local start = W.start(node) + 1
  local function add(stop)
    local value = vim.trim(d.src:sub(start + 1, stop))
    if value ~= "" then table.insert(parts, value) end
  end
  for child in node:iter_children() do
    if child:type() == "," then
      add(W.start(child))
      start = W.stop(child)
    end
  end
  add(W.stop(node) - 1)
  return parts
end
local function declaration(n)
  local fn = W.ancestor(n, funcs)
  if not fn then return end
  local p = W.child(fn, params)
  if not p then return end
  local outer = fn:type() == "function_declarator" and fn:parent() or fn
  local id = identifier(fn)
  if not id or id ~= n then return end
  return fn, p, outer
end
function M.describe(d, n)
  local fn, p, outer = declaration(n)
  if not fn then return end
  local ret = outer:field("return_type")[1] or outer:field("type")[1] or outer:field("result")[1]
  if d.lang == "kotlin" and p:next_named_sibling() and p:next_named_sibling():type() ~= "function_body" then
    ret = p:next_named_sibling()
  end
  local names = {}
  for c in p:iter_children() do
    if c:named() and not c:type():find "comment" and not c:type():find "modifier" then
      local id = identifier(c)
      if c:type() == "parameter_declaration" and d.lang == "go" then
        for _, key in ipairs(c:field "name") do
          table.insert(names, key)
        end
      elseif d.lang ~= "kotlin" or c:type() == "parameter" then
        table.insert(names, id)
      end
    end
  end
  local rows = list(d, p)
  local args = {}
  for i, raw in ipairs(rows) do
    local key = names[i] and d:text(names[i]) or raw
    if d.lang == "go" and raw == key and names[i] then
      local group = names[i]:parent()
      local type_node = group:field("type")[1]
      if type_node then raw = raw .. " " .. d:text(type_node) end
    end
    if raw:find "self" and raw:match "self$" then key = "self" end
    table.insert(
      args,
      {
        raw = raw,
        key = key,
        node = names[i],
        index = i,
        locked = key == "self" or key == "cls" or raw:find "%.%.%." ~= nil or raw:match "^%*" ~= nil,
      }
    )
  end
  return { d = d, id = n, fn = fn, outer = outer, params = p, ret = ret, args = args, returns = d:text(ret) }
end
local function key_for(raw, lang)
  if lang == "c" or lang == "cpp" then return raw:match "([%w_]+)%s*$" end
  if lang == "rust" then raw = raw:gsub("^mut%s+", "") end
  return raw:match "^([%w_]+)"
end
function M.parse(lines, sig)
  local args, seen = {}, {}
  for i = 1, #lines - 1 do
    local index, value = lines[i]:match "^%s*%[(%d+)%]%s*(.+)$"
    index = tonumber(index)
    value = value or lines[i]
    local raw, expr = value:match "^(.-)%s+=>%s+(.+)$"
    raw = raw or value
    local old = index and sig.args[index]
    assert(old or (not index and expr), "New parameters need a caller expression after =>")
    assert(not index or not seen[index], "Duplicate parameter number")
    if index then seen[index] = true end
    local key = old and old.raw == raw and old.key or key_for(raw, sig.d.lang)
    assert(key and not seen[key], "Invalid or duplicate name")
    seen[key] = true
    table.insert(args, { raw = raw, key = key, index = index, expr = expr })
  end
  for i, a in ipairs(sig.args) do
    if a.locked then assert(args[i] and args[i].raw == a.raw, "Preserve receivers and variadic parameters") end
  end
  return args, assert(lines[#lines]:match "^Return:%s*(.*)$", "Keep the Return line last")
end
function M.reorder(old, new, values, notes, where, named)
  local result, by_name, used = {}, {}, {}
  local offset = old[1] and (old[1].key == "self" or old[1].key == "cls") and 1 or 0
  local named_args = {}
  for i, arg in ipairs(values) do
    local key, expr
    if named then
      key, expr = arg:match "^([%w_]+)%s*=%s*([^=].*)$"
    end
    if key then
      table.insert(named_args, { key = key, value = expr, i = i })
      by_name[key] = true
    end
  end
  local missing = false
  for i, a in ipairs(new) do
    if i > offset then
      local prev = a.index and old[a.index]
      local j = prev and a.index - offset
      if not prev then
        table.insert(result, missing and a.key .. " = " .. a.expr or a.expr)
      elseif by_name[prev.key] or not values[j] or named_args[1] and j >= named_args[1].i then
        missing = true
      elseif prev.raw:find "%.%.%." or prev.raw:match "^%*" then
        for k = j, #values - #named_args do
          table.insert(result, values[k])
          used[k] = true
        end
      else
        assert(not missing or named, "Cannot reorder omitted positional arguments")
        table.insert(result, missing and a.key .. " = " .. values[j] or values[j])
        used[j] = true
      end
    end
  end
  for _, arg in ipairs(named_args) do
    for _, a in ipairs(new) do
      if a.index and old[a.index].key == arg.key then
        table.insert(result, a.key .. " = " .. arg.value)
        used[arg.i] = true
      end
    end
  end
  for i, v in ipairs(values) do
    if not used[i] and (v:find "%(" or v:find "[=+%-]" or v:find "await") then
      table.insert(notes, "Possible side effects at " .. where .. " · removing " .. v)
    end
  end
  return result
end
function M.plan(w, sig, args, returns)
  local pending, seen, defs, callsites = { { sig.d, sig.id } }, {}, {}, {}
  local hierarchy = false
  while #pending > 0 do
    local d, n = unpack(table.remove(pending, 1))
    local key = d.uri .. ":" .. W.start(n)
    if not seen[key] then
      seen[key] = true
      local def = M.describe(d, n)
      if def then
        table.insert(defs, def)
        local text = d:text(def.outer)
        local inherited = text:find "override"
          or text:find "virtual"
          or text:find "abstract"
          or W.ancestor(n, { "trait_item", "interface_declaration", "interface_type", "trait_declaration" })
        hierarchy = hierarchy or inherited
        local refs = w:refs(d, n)
        for _, method in ipairs { "definition", "declaration", "implementation" } do
          if
            (
              method ~= "implementation"
              or inherited
              or def.fn:type():find "method"
              or W.ancestor(n, { "class_body", "impl_item", "class_definition", "field_declaration_list" })
            ) and w.client:supports_method("textDocument/" .. method, d.buf)
          then
            vim.list_extend(refs, w:request(d, n, method))
          end
        end
        for _, ref in ipairs(refs) do
          table.insert(pending, { w:resolve(ref) })
        end
      else
        local call = W.ancestor(n, calls)
        local suffix = call and (W.child(call, { "call_suffix" }) or call)
        local values = W.child(suffix, { "arguments", "argument_list", "value_arguments" })
        local where = d.path .. ":" .. (n:start() + 1)
        if values and W.start(n) < W.start(values) then
          table.insert(callsites, { d, values, where })
        else
          table.insert(w.notes, "Manual change · " .. where)
        end
      end
    end
  end
  assert(not hierarchy or #defs > 1, "Cannot resolve every implementation")
  for _, def in ipairs(defs) do
    local d = def.d
    assert(#def.args == #sig.args, "Inconsistent declarations")
    if def.ret and returns ~= sig.returns then assert(not returns:find "\n", "Invalid return type") end
    local rows = {}
    for _, arg in ipairs(args) do
      table.insert(rows, arg.raw)
    end
    d:replace(def.params, "(" .. table.concat(rows, ", ") .. ")")
    if returns ~= sig.returns then
      if def.ret then
        d:replace(def.ret, returns)
      else
        local sep = ({ python = " -> ", rust = " -> ", typescript = ": ", tsx = ": ", kotlin = ": ", go = " " })[d.lang]
        assert(sep, "No return annotation for this language")
        d:add(W.stop(def.params), W.stop(def.params), sep .. returns)
      end
    end
    for i, prev in ipairs(def.args) do
      local replacement
      for _, a in ipairs(args) do
        if a.index == i then replacement = a.key end
      end
      if replacement ~= prev.key then
        assert(not prev.locked, "Cannot remove or rename a receiver or variadic parameter")
        W.walk(def.outer, function(id)
          if W.start(id) > W.stop(def.params) and id:type():find "identifier" and d:text(id) == prev.key then
            assert(replacement, "Parameter used at " .. d.path .. ":" .. (id:start() + 1))
            d:replace(id, replacement)
          end
        end)
      end
    end
  end
  for _, site in ipairs(callsites) do
    local d, values, where = unpack(site)
    local rewritten =
      M.reorder(sig.args, args, list(d, values), w.notes, where, d.lang == "python" or d.lang == "kotlin")
    d:replace(values, "(" .. table.concat(rewritten, ", ") .. ")")
  end
  w.format = true
end
function M.run()
  local w = W.new()
  local sig = M.describe(w.doc, w.node)
  if not sig then
    local def = assert(w:request(w.doc, w.node, "definition")[1], "No function definition")
    sig = assert(M.describe(w:resolve(def)), "Select a function name")
  end
  local lines = {}
  for i, a in ipairs(sig.args) do
    table.insert(lines, ("[%d] %s"):format(i, a.raw))
  end
  table.insert(lines, "Return: " .. sig.returns)
  vim.cmd "botright new"
  local buf = vim.api.nvim_get_current_buf()
  vim.bo.buftype = "nofile"
  vim.bo.bufhidden = "wipe"
  vim.bo.swapfile = false
  vim.wo.winbar =
    "Change Signature · keep [id] when moving · add parameter => expression · Enter previews · q cancels"
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  local function close()
    vim.api.nvim_buf_delete(buf, { force = true })
  end
  vim.keymap.set("n", "q", close, { buffer = buf })
  vim.keymap.set(
    "n",
    "<CR>",
    W.guard(function()
      local args, ret = M.parse(vim.api.nvim_buf_get_lines(buf, 0, -1, false), sig)
      close()
      M.plan(w, sig, args, ret)
      w:preview "Change signature"
    end),
    { buffer = buf }
  )
end
return M
