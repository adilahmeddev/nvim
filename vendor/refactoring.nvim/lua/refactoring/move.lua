local W = require "refactoring.workspace"
local M = {}
local kinds = {
  "mod_item",
  "function_declaration",
  "function_definition",
  "function_item",
  "struct_item",
  "class_declaration",
  "class_definition",
  "enum_item",
  "trait_item",
  "const_item",
  "type_item",
  "type_declaration",
  "interface_declaration",
  "type_alias_declaration",
  "lexical_declaration",
  "const_declaration",
  "property_declaration",
  "variable_declaration",
  "expression_statement",
  "export_statement",
  "decorated_definition",
}
local function identifier(node)
  local name = node:field("name")[1]
  if name then return name end
  for c in node:iter_children() do
    if c:named() and (c:type() == "identifier" or c:type() == "simple_identifier" or c:type() == "type_identifier") then
      return c
    end
    if
      c:named()
      and (
        vim.tbl_contains(kinds, c:type())
        or vim.tbl_contains({ "variable_declarator", "assignment", "type_spec", "const_spec" }, c:type())
      )
    then
      local id = identifier(c)
      if id then return id end
    end
  end
end
local function module(path, lang)
  local root = vim.fs.root(path, { "go.mod", "Cargo.toml", "pyproject.toml", ".git" }) or vim.uv.cwd()
  local rel = vim.fs.relpath(root, path) or vim.fs.basename(path)
  if lang == "go" then
    local mod = vim.fs.find("go.mod", { path = root })[1]
    local base = mod and table.concat(vim.fn.readfile(mod), "\n"):match "module%s+(%S+)"
    return (base or "") .. (vim.fs.dirname(rel) == "." and "" or "/" .. vim.fs.dirname(rel))
  end
  rel = rel:gsub("^src/", ""):gsub("%.[^.]+$", "")
  if lang == "rust" then return "crate::" .. rel:gsub("/", "::"):gsub("::mod$", "") end
  return rel:gsub("/", ".")
end
local function relative(from, to)
  local dir = vim.fs.dirname(from)
  local prefix = ""
  while dir and not vim.fs.relpath(dir, to) do
    local parent = vim.fs.dirname(dir)
    assert(parent ~= dir, "Destination on a different drive")
    dir = parent
    prefix = prefix .. "../"
  end
  return (prefix == "" and "./" or prefix) .. vim.fs.relpath(dir, to)
end
function M.import(d, dest, name)
  local lang = d.lang
  local path = relative(d.path, dest.path)
  local mod = module(dest.path, lang)
  if lang == "typescript" or lang == "tsx" then
    return ("import { %s } from '%s';"):format(name, path:gsub("%.tsx?$", ""))
  end
  if lang == "kotlin" then return "import " .. dest.package .. "." .. name end
  if lang == "python" then return "from " .. mod .. " import " .. name end
  if lang == "rust" then return "use " .. mod .. "::" .. name .. ";" end
  if lang == "zig" then return ('const %s = @import("%s").%s;'):format(name, path:gsub("^%./", ""), name) end
  if lang == "go" then return 'import "' .. mod .. '"' end
end
local function package_name(d)
  return d.src:match "package%s+([%w_.]+)"
end
local function header(d, line)
  if not line or line == "" or d.src:find(line, 1, true) then return end
  d.header = d.header or {}
  if not vim.tbl_contains(d.header, line) then table.insert(d.header, line) end
end
local function whole_import(line)
  return line:match "^%s*import%s"
    or line:match "^%s*from%s"
    or line:match "^%s*use%s"
    or line:match "^%s*const%s+.-@import"
end
local function word(name)
  return "%f[%w_]" .. vim.pesc(name) .. "%f[^%w_]"
end
local function conflict(w, msg)
  w.conflict = true
  table.insert(w.notes, msg)
end
function M.plan(w, selected, path)
  local src = w.doc
  w.organize = true
  local dest = w:load(vim.uri_from_fname(path))
  assert(dest ~= src and dest.lang == src.lang, "Choose another file in the same language")
  local lang = src.lang
  local same = vim.fs.dirname(src.path) == vim.fs.dirname(dest.path)
  dest.package = package_name(dest)
    or (lang == "go" and not same and vim.fs.basename(vim.fs.dirname(dest.path)) or package_name(src))
  if dest.src == "" and dest.package then header(dest, "package " .. dest.package .. "\n") end
  if #selected == 1 then
    local id = identifier(selected[1])
    if id and (lang == "go" or lang == "rust") then
      local name = src:text(id)
      if vim.fs.basename(path):lower() == (name .. "." .. vim.fn.fnamemodify(src.path, ":e")):lower() and same then
        local native = lang == "go" and "move.*new file" or "move module to"
        if w:server_action(id, native) then return w:preview "Move declaration" end
      end
    end
  end
  local moved = {}
  for _, node in ipairs(selected) do
    local id = assert(identifier(node), "Select a named, top-level declaration")
    local name = src:text(id)
    local a, b = W.attached(node)
    local code = src.src:sub(a + 1, b)
    local public = ({ zig = "pub ", rust = "pub ", typescript = "export ", tsx = "export " })[lang]
    local pat = word(name)
    for c in dest.root:iter_children() do
      if vim.tbl_contains(kinds, c:type()) and dest:text(identifier(c)) == name then
        conflict(w, "Name already declared · " .. name)
      end
    end
    if lang == "go" and not same and not name:match "^%u" then
      conflict(w, "Go requires renaming " .. name .. " to export it")
    end
    if lang == "go" and not same and dest.src:find('"' .. module(src.path, lang) .. '"', 1, true) then
      conflict(w, "Possible Go package cycle")
    end
    local needs_visibility = false
    for _, loc in ipairs(w:refs(src, id)) do
      local d, n = w:resolve(loc)
      local inside = false
      if d == src then
        for _, s in ipairs(selected) do
          if W.start(n) >= W.start(s) and W.stop(n) <= W.stop(s) then inside = true end
        end
      end
      if
        not inside
        and d ~= dest
        and not (lang == "go" and vim.fs.dirname(d.path) == vim.fs.dirname(dest.path))
        and not (lang == "kotlin" and package_name(d) == dest.package)
      then
        needs_visibility = true
        local line = vim.api.nvim_buf_get_lines(d.buf, n:start(), n:start() + 1, false)[1]
        if whole_import(line) then
          local start = W.start(n) - select(2, n:start())
          local count = 0
          local names = line:match "{(.-)}" or line:match "import%s+(.+)$" or ""
          names:gsub(",", function()
            count = count + 1
          end)
          if count > 0 then
            local new = line:gsub(pat .. "%s*,%s*", ""):gsub(",%s*" .. pat, "")
            d:add(start, start + #line, new)
          else
            d:add(start, start + #line, "")
          end
        elseif lang == "go" then
          local parent = n:parent()
          local value = dest.package .. "." .. name
          if parent:type() == "selector_expression" then
            d:replace(parent, value)
          else
            d:replace(n, value)
          end
        end
        header(d, M.import(d, dest, name))
      end
    end
    if
      needs_visibility and ((public and not src:text(node):match("^" .. public)) or src:text(node):match "^private%s")
    then
      table.insert(w.notes, "Requires widening visibility · " .. name)
      w.widen = true
      code = code:sub(1, W.start(node) - a) .. (public or "") .. code:sub(W.start(node) - a + 1):gsub("^private%s+", "")
    end
    table.insert(moved, code)
    W.remove(src, a, b)
  end
  local body = table.concat(moved, "\n\n")
  local remaining = src:result()
  local pos = 0
  for line in (src.src .. "\n"):gmatch "([^\n]*)\n" do
    if whole_import(line) then
      local names = line:match "{(.-)}" or line:match "const%s+(%w+)" or line:match "([%w_]+)[\"';]*%s*$" or ""
      local copy, keep = false, false
      for key in names:gmatch "[%w_]+" do
        copy = copy or body:find(word(key))
        keep = keep or remaining:gsub(vim.pesc(line), "", 1):find(word(key))
      end
      if copy then
        local copy_line = line
        if not same and (lang == "typescript" or lang == "tsx" or lang == "zig") then
          copy_line = line:gsub("(['\"])(%.%.?/[^'\"]+)%1", function(quote, rel)
            return quote .. relative(dest.path, vim.fs.normalize(vim.fs.dirname(src.path) .. "/" .. rel)) .. quote
          end)
        end
        header(dest, copy_line)
        if not keep then src:add(pos, pos + #line, "") end
      end
    end
    pos = pos + #line + 1
  end
  if lang == "rust" and dest.src == "" then
    local dir = vim.fs.dirname(path)
    local parent = vim.fs.find({ "mod.rs", "lib.rs", "main.rs" }, { path = dir })[1] or dir .. ".rs"
    assert(vim.uv.fs_stat(parent), "Cannot identify parent Rust module")
    header(w:load(vim.uri_from_fname(parent)), "mod " .. vim.fs.basename(path):gsub("%.rs$", "") .. ";")
  end
  for _, d in pairs(w.docs) do
    if d.header then
      local first = d.src:match "^.-package%s+[%w_.]+[^\n]*\n" or d.src:match "^#![^\n]*\n" or ""
      local imports = table.concat(d.header, "\n") .. "\n"
      if d == dest and d.src == "" then
        body = imports .. body
      else
        d:add(#first, #first, imports)
      end
    end
  end
  dest:add(#dest.src, #dest.src, (dest.src == "" and "" or "\n\n") .. body)
  w.format = true
  w:preview "Move declaration"
end
function M.run()
  local visual = vim.fn.mode():match "[vV]"
  local first, last = vim.fn.line ".", vim.fn.line "."
  if visual then
    first, last = math.min(first, vim.fn.line "v"), math.max(last, vim.fn.line "v")
    vim.cmd.normal { vim.keycode "<Esc>", bang = true }
  end
  local w = W.new()
  assert(
    vim.tbl_contains({ "rust", "zig", "go", "kotlin", "typescript", "tsx", "python" }, w.doc.lang),
    "Unsupported language"
  )
  local selected = {}
  for node in w.doc.root:iter_children() do
    if node:start() < last and node:end_() >= first - 1 and vim.tbl_contains(kinds, node:type()) then
      table.insert(selected, node)
    end
  end
  assert(#selected > 0, "Select a top-level declaration")
  local root = vim.fs.root(w.doc.path, ".git") or vim.uv.cwd()
  local files = vim
    .system({ "rg", "--files", "-g", "*." .. vim.fn.fnamemodify(w.doc.path, ":e") }, { cwd = root, text = true })
    :wait().stdout
  local rows = { "New file…", unpack(vim.split(files, "\n", { trimempty = true })) }
  local function move(path)
    if not path or path == "" then return end
    M.plan(w, selected, vim.fs.normalize(vim.fn.fnamemodify(path, ":p")))
  end
  vim.ui.select(
    rows,
    { prompt = "Destination" },
    W.guard(function(file, i)
      if i == 1 then
        vim.ui.input(
          { prompt = "New file: ", default = vim.fs.dirname(w.doc.path) .. "/", completion = "file" },
          W.guard(move)
        )
      elseif file then
        move(root .. "/" .. file)
      end
    end)
  )
end
return M
