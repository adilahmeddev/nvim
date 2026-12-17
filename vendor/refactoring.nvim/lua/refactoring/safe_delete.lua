local W = require "refactoring.workspace"
local S = require "refactoring.signature"
local M = {}
local declarations = {
  "function_declaration",
  "function_item",
  "method_declaration",
  "method_definition",
  "function_definition",
  "class_definition",
  "class_declaration",
  "type_declaration",
  "type_alias_declaration",
  "type_item",
  "struct_item",
  "enum_item",
  "trait_item",
  "const_item",
  "const_declaration",
  "variable_declaration",
  "let_declaration",
  "declaration",
  "field_declaration",
  "field_definition",
  "property_declaration",
  "var_declaration",
  "lexical_declaration",
  "expression_statement",
  "parameter",
  "parameter_declaration",
  "required_parameter",
  "optional_parameter",
  "typed_parameter",
}
function M.run()
  local w = W.new()
  local d, n = w.doc, w.node
  w.organize = true
  local decl = W.ancestor(n, declarations)
  local params = W.ancestor(n, { "parameter_list", "parameters", "formal_parameters", "function_value_parameters" })
  if params then
    local fn = params:parent()
    local id = fn:field("name")[1] or fn:field("declarator")[1] or W.child(fn, { "simple_identifier" })
    local sig = assert(S.describe(d, id), "Cannot identify parameter")
    local args = vim.tbl_filter(function(a)
      return a.node ~= n
    end, sig.args)
    assert(#args < #sig.args, "Select the parameter name")
    w:refs(d, n)
    S.plan(w, sig, args, sig.returns)
    -- A native action may account for extra language-specific callers.
    local edits = {}
    for _, doc in pairs(w.docs) do
      edits[doc] = doc.edits
      doc.edits = {}
    end
    if not w:server_action(n, "remove unused parameter") then
      for doc, saved in pairs(edits) do
        doc.edits = saved
      end
    end
    return w:preview "Delete parameter"
  end
  assert(decl and n:type():find "identifier", "Place the cursor on a declaration name")
  if decl:type() == "expression_statement" then
    assert(W.child(decl, { "assignment", "assignment_statement" }), "Place cursor on a binding, not a use")
  end
  assert(not W.ancestor(n, { "call_expression", "function_call", "call" }), "Place cursor on the declaration")
  local id = decl:field("name")[1] or decl:field("pattern")[1]
  if not id then W.walk(decl, function(c)
    if c:type():find "identifier" and not id then id = c end
  end) end
  if id ~= n then
    local defs = w:request(d, n, "definition")
    local same = false
    for _, loc in ipairs(defs) do
      local doc, node = w:resolve(loc)
      same = same or (doc == d and n == node)
    end
    assert(same and not W.ancestor(n, { "call_expression", "function_call", "call" }), "Select the declaration itself")
  end
  local a, b = W.attached(decl)
  local public = d:text(decl):match "^pub"
    or d:text(decl):match "^export"
    or d.lang == "go" and d:text(n):match "^%u"
    or (d.lang ~= "zig" and d.lang ~= "rust" and not d:text(decl):find "private")
  if public then table.insert(w.notes, "Public symbol · usages outside the workspace cannot be checked") end
  local refs = w:refs(d, n)
  if
    (
      decl:type():find "method" or W.ancestor(
        n,
        { "class_body", "impl_item", "class_definition", "interface_declaration" }
      )
    ) and w.client:supports_method("textDocument/implementation", d.buf)
  then
    vim.list_extend(refs, w:request(d, n, "implementation"))
  end
  local used = d:text(decl):find "override"
    or d:text(decl):find "virtual"
    or W.ancestor(n, { "impl_item", "interface_declaration" })
  for _, loc in ipairs(refs) do
    local doc, ref = w:resolve(loc)
    if doc ~= d or W.start(ref) < a or W.start(ref) >= b then
      used = true
      table.insert(w.notes, "Used at " .. doc.path .. ":" .. (ref:start() + 1))
    end
  end
  local function preview()
    if not w:server_action(n, "safe delete") then W.remove(d, a, b) end
    w:preview "Safe delete"
  end
  if used then
    require("trouble").open { mode = "lsp_references", focus = false }
    vim.ui.select(
      { "Cancel", "Delete anyway" },
      { prompt = "Declaration in use" },
      W.guard(function(_, i)
        if i == 2 then preview() end
      end)
    )
  else
    preview()
  end
end
return M
