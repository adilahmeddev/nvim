local M = {}
local lib = require("neotest.lib")
local function child(node, kind)
  for c in node:iter_children() do
    if c:type() == kind then
      return c
    end
  end
end
function M.discover(path, source)
  if not source:find("@[%w_.]*Test") then
    return
  end
  local tree =
    vim.treesitter.get_string_parser(source, "kotlin"):parse()[1]:root()
  local positions = {
    {
      type = "file",
      path = path,
      name = vim.fs.basename(path),
      range = { tree:range() },
      junit = true,
      classes = {},
    },
  }
  local pkg = source:match("package%s+([%w_%.]+)")
  local count = 0
  local function text(n)
    return n and vim.treesitter.get_node_text(n, source) or ""
  end
  local function visit(node, parent, disabled)
    local kind = node:type()
    if kind == "class_declaration" or kind == "function_declaration" then
      local class = kind == "class_declaration"
      local mods = text(child(node, "modifiers"))
      local name = text(
        child(node, class and "type_identifier" or "simple_identifier")
      ):gsub("^`(.*)`$", "%1")
      disabled = disabled
        or mods:find("@[%w_.]*Disabled")
        or mods:find("@[%w_.]*Ignore")
      local fqn = class
          and ((parent and parent .. "$" or pkg and pkg .. "." or "") .. name)
        or parent
      if
        class
        or (
          parent
          and (
            mods:match("@[%w_.]*Test%f[%W]")
            or mods:match("@[%w_.]*ParameterizedTest%f[%W]")
          )
        )
      then
        table.insert(
          positions,
          {
            type = class and "namespace" or "test",
            name = name,
            path = path,
            class = fqn,
            range = { node:range() },
            disabled = disabled ~= nil,
            junit = true,
          }
        )
        if not class then
          count = count + 1
          positions[1].classes[fqn] = true
        end
      end
      if not class then
        return
      end
      parent = fqn
    end
    for c in node:iter_children() do
      if c:named() then
        visit(c, parent, disabled)
      end
    end
  end
  visit(tree)
  if count > 0 then
    return lib.positions.parse_tree(positions)
  end
end

function M.spec(pos, root)
  local module = vim.fs.root(pos.path, { "build.gradle.kts", "build.gradle" })
    or root
  local build =
    vim.fs.find({ "build.gradle.kts", "build.gradle" }, { path = module })[1]
  local config = build and table.concat(vim.fn.readfile(build), "\n") or ""
  local android = config:find("com.android.", 1, true)
    or config:find("android%s*{")
    or config:find("plugins.android.", 1, true)
  local task = android and "testDebugUnitTest" or "test"
  local rel = vim.fs.relpath(root, module) or ""
  local target = (rel == "" or rel == ".") and ":" .. task
    or ":" .. rel:gsub("[/\\]", ":") .. ":" .. task
  local cmd = {
    vim.fn.has("win32") == 1 and root .. "/gradlew.bat" or "./gradlew",
    target,
    "--console=plain",
    "--rerun-tasks",
  }
  local classes = pos.classes or { [pos.class] = true }
  for _, class in ipairs(vim.tbl_keys(classes)) do
    vim.list_extend(
      cmd,
      { "--tests", class .. (pos.type == "test" and "." .. pos.name or "") }
    )
  end
  return {
    cwd = root,
    command = cmd,
    context = {
      junit = true,
      dir = module .. "/build/test-results/" .. task,
      start = os.time(),
    },
  }
end

local function decode(s)
  return (
    s:gsub("<!%[CDATA%[(.-)%]%]>", "%1")
      :gsub("&lt;", "<")
      :gsub("&gt;", ">")
      :gsub("&quot;", '"')
      :gsub("&apos;", "'")
      :gsub("&amp;", "&")
  )
end
function M.reports(xml, tree, result)
  local cases = {}
  -- Normalize empty elements before iterating through test cases.
  xml = xml:gsub("(<testcase%s[^>]-)/>", "%1></testcase>")
  for attrs, body in xml:gmatch("<testcase%s(.-)>(.-)</testcase>") do
    local class = attrs:match('classname="(.-)"')
    local name = decode(attrs:match('%f[%a]name="(.-)"') or "")
    for _, p in tree:iter() do
      if
        p.type == "test"
        and p.class == class
        and (name == p.name or name:find("^" .. vim.pesc(p.name) .. "[%s%(%[]"))
      then
        local entry = cases[p.id]
          or { status = "skipped", short = "", errors = {}, output = result.output }
        local fail = body:match("<failure(.-)</failure>")
          or body:match("<error(.-)</error>")
          or body:match("<failure(.-)/>")
        if fail then
          local message = name
            .. "\n"
            .. decode(fail:match('message="(.-)"') or "")
            .. "\n"
            .. decode(fail:match(">(.*)") or "")
          local line =
            message:match(vim.pesc(vim.fs.basename(p.path)) .. ":(%d+)")
          table.insert(
            entry.errors,
            { message = message, line = line and tonumber(line) - 1
              or p.range[1] }
          )
          entry.status = "failed"
          entry.short = entry.short .. message .. "\n"
        elseif not body:find("<skipped") and entry.status ~= "failed" then
          entry.status = "passed"
        end
        cases[p.id] = entry
      end
    end
  end
  for _, p in tree:iter() do
    if p.type == "test" and p.disabled then
      cases[p.id] = { status = "skipped" }
    end
  end
  return cases
end
function M.results(spec, result, tree)
  local reports = {}
  for _, file in
    ipairs(vim.fn.globpath(spec.context.dir, "TEST-*.xml", false, true))
  do
    if vim.fn.getftime(file) >= spec.context.start then
      table.insert(reports, table.concat(vim.fn.readfile(file), "\n"))
    end
  end
  local cases = M.reports(table.concat(reports, "\n"), tree, result)
  local failure = false
  for _, entry in pairs(cases) do
    if entry.status == "failed" then
      failure = true
    end
  end
  if (result.code ~= 0 and not failure) or not next(cases) then
    local msg = table.concat(vim.fn.readfile(result.output), "\n")
    cases[tree:data().id] =
      { status = "failed", output = result.output, short = msg, errors = {
        { message = msg },
      } }
    for _, p in tree:iter() do
      if p.type == "test" and not cases[p.id] then
        cases[p.id] = {
          status = "failed",
          output = result.output,
          short = msg,
          errors = { { message = msg, line = p.range[1] } },
        }
      end
    end
    vim.notify(msg, vim.log.levels.ERROR)
  end
  return cases
end
return M
