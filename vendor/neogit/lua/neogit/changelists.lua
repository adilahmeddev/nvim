local M = {}
local function git(root, args, env)
  local cmd = { "git", "--literal-pathspecs", "-C", root }
  vim.list_extend(cmd, args)
  local r = vim.system(cmd, { text = true, env = env }):wait()
  assert(r.code == 0, r.stderr)
  if vim.tbl_contains(args, "-z") then
    return r.stdout or ""
  end
  return vim.trim(r.stdout or "")
end
function M.load(root)
  local path = vim.fs.normalize(git(root, { "rev-parse", "--absolute-git-dir" }))
    .. "/neogit-changelists.json"
  local state = { names = { "Default" }, active = "Default", default = "Default", files = {}, shelves = {} }
  if vim.uv.fs_stat(path) then
    state = vim.json.decode(table.concat(vim.fn.readfile(path), "\n"))
  end
  return setmetatable({ state = state, root = root, path = path }, { __index = M })
end
function M:save()
  local tmp = self.path .. "." .. vim.fn.getpid()
  vim.fn.writefile({ vim.json.encode(self.state) }, tmp, "s")
  assert(vim.uv.fs_rename(tmp, self.path))
end
function M:sync(status)
  local files, renamed = {}, {}
  for _, key in ipairs { "unstaged", "untracked", "staged" } do
    for _, item in ipairs(status[key].items) do
      if item.original_name and item.mode == "R" then
        renamed[item.name] = item.original_name
      end
      files[item.name] = self.state.files[item.name]
        or self.state.files[renamed[item.name]]
        or self.state.active
    end
  end
  if not vim.deep_equal(files, self.state.files) or not vim.deep_equal(renamed, self.state.renamed or {}) then
    self.state.renamed = renamed
    self.state.files = files
    self:save()
  end
end
function M:add(name)
  assert(name and name:match("%S") and not name:find("[\r\n]"), "Invalid changelist name")
  assert(not vim.tbl_contains(self.state.names, name), "Changelist exists")
  table.insert(self.state.names, name)
end
function M:rename(old, new)
  local s = self.state
  assert(old ~= s.default or new, "Cannot delete the default list")
  if new then
    self:add(new)
  end
  s.names = vim.tbl_filter(function(v)
    return v ~= old
  end, s.names)
  for file, name in pairs(s.files) do
    if name == old then
      s.files[file] = new or s.default
    end
  end
  if s.active == old then
    s.active = new or s.default
  end
  if s.default == old then
    s.default = new
  end
end
function M:paths(name)
  local files = {}
  for path, list in pairs(self.state.files) do
    if list == name then
      table.insert(files, path)
      local origin = (self.state.renamed or {})[path]
      if origin then
        assert(not self.state.files[origin], "Resolve the reused rename path " .. origin)
        table.insert(files, origin)
      end
    end
  end
  assert(#files > 0, "Empty changelist")
  return files
end
function M:commit(name)
  local paths = self:paths(name)
  local untracked =
    git(self.root, vim.list_extend({ "ls-files", "--others", "--exclude-standard", "-z", "--" }, paths))
  if untracked ~= "" then
    git(self.root, vim.list_extend({ "add", "--" }, vim.split(untracked, "\0", { trimempty = true })))
  end
  paths = vim.tbl_map(function(p)
    return ":(top,literal)" .. p
  end, paths)
  local cli = require("neogit.lib.git").cli
  require("neogit.lib.async").void(function()
    require("neogit.client").wrap(cli.commit.only.files(unpack(paths)), {
      autocmd = "NeogitCommitComplete",
      interactive = true,
      show_diff = false,
      msg = { success = "Committed " .. name, fail = "Commit failed" },
    })
  end)()
end
-- Keep patches binary-safe. The stash's second parent records the selected
-- index and the third records untracked files. Other lists stay out of both.
local function patch(root, args)
  local cmd = {
    "git",
    "--literal-pathspecs",
    "-C",
    root,
    "diff",
    "--binary",
    "--no-renames",
    "--no-ext-diff",
    "--no-textconv",
  }
  local result = vim.system(vim.list_extend(cmd, args)):wait()
  assert(result.code == 0, result.stderr)
  return result.stdout or ""
end
local function apply(root, data, cached, check, env)
  if data == "" then
    return
  end
  local cmd = { "git", "-C", root, "apply", "--binary", "--whitespace=nowarn" }
  if cached then
    table.insert(cmd, "--cached")
  end
  if check then
    table.insert(cmd, "--check")
  end
  local result = vim.system(cmd, { stdin = data, env = env }):wait()
  assert(result.code == 0, result.stderr)
end
function M:shelve(name)
  local paths = self:paths(name)
  -- A temporary index prevents stash from including other lists' staged changes.
  local env = { GIT_INDEX_FILE = vim.fn.tempname() }
  git(self.root, { "read-tree", "HEAD" }, env)
  local ok, err = pcall(function()
    local staged = patch(self.root, vim.list_extend({ "--cached", "HEAD", "--" }, paths))
    apply(self.root, staged, true, false, env)
    local old = git(self.root, { "stash", "list", "-1", "--format=%H" })
    git(self.root, vim.list_extend({ "stash", "push", "--include-untracked", "-m", name, "--" }, paths), env)
    local id = git(self.root, { "rev-parse", "refs/stash" })
    assert(old ~= id, "Nothing shelved")
    self.state.shelves[id] = { name = name, paths = paths }
    self:save()
    git(self.root, vim.list_extend({ "reset", "-q", "HEAD", "--" }, paths))
  end)
  os.remove(env.GIT_INDEX_FILE)
  if not ok then
    error(err)
  end
end
function M:unshelve(id)
  local entry = assert(self.state.shelves[id])
  local list = git(self.root, { "stash", "list", "--format=%H" })
  local i = 0
  for hash in list:gmatch("[^\r\n]+") do
    if hash == id then
      local work = patch(self.root, { id .. "^1", id })
      local staged = patch(self.root, { id .. "^1", id .. "^2" })
      local extra = vim
        .system({ "git", "-C", self.root, "diff-tree", "--root", "--no-commit-id", "--binary", "-p", id .. "^3" })
        :wait()
      assert(extra.code == 0, extra.stderr)
      work = work .. (extra.stdout or "")
      apply(self.root, staged, true, true)
      apply(self.root, work, false, true)
      apply(self.root, work, false, false)
      apply(self.root, staged, true, false)
      if not vim.tbl_contains(self.state.names, entry.name) then
        self:add(entry.name)
      end
      for _, file in ipairs(entry.paths) do
        self.state.files[file] = entry.name
      end
      self.state.shelves[id] = nil
      self:save()
      local ref = "stash@{" .. i .. "}"
      if git(self.root, { "rev-parse", ref }) == id then
        git(self.root, { "stash", "drop", ref })
      end
      return
    end
    i = i + 1
  end
  error("Shelf no longer exists")
end
function M.menu(view, move)
  local lists = M.load(view.root)
  local s = lists.state
  local item = view.buffer.ui:get_item_under_cursor()
  local function done(fn)
    return function(value)
      if not value or value == "" then
        return
      end
      local ok, err = pcall(fn, value)
      if not ok then
        return vim.notify(err, vim.log.levels.ERROR)
      end
      lists:save()
      view:dispatch_refresh()
    end
  end
  local function list_picker(prompt)
    return {
      prompt = prompt,
      kind = "workspace",
      format_item = function(name)
        return name == s.active and "Active · " .. name or name
      end,
    }
  end
  if move then
    if not item or not s.files[item.name] then
      return vim.notify("Select a changed file")
    end
    local function assign(name)
      s.files[item.name] = name
    end
    vim.ui.select(
      { "New changelist…", unpack(s.names) },
      list_picker("Move " .. item.name),
      function(name, i)
        if i == 1 then
          vim.ui.input(
            { prompt = "New list: " },
            done(function(n)
              lists:add(n)
              assign(n)
            end)
          )
        else
          done(assign)(name)
        end
      end
    )
    return
  end
  vim.ui.select(
    { "Activate", "Create", "Rename", "Delete", "Commit", "Shelve", "Unshelve" },
    { prompt = "Changelists · " .. s.active },
    function(action)
      if not action then
        return
      end
      if action == "Create" then
        return vim.ui.input(
          { prompt = "New list: " },
          done(function(n)
            lists:add(n)
            s.active = n
          end)
        )
      end
      if action == "Unshelve" then
        return vim.ui.select(
          vim.tbl_keys(s.shelves),
          {
            prompt = action,
            format_item = function(id)
              return s.shelves[id].name .. " " .. id:sub(1, 8)
            end,
          },
          done(function(id)
            lists:unshelve(id)
          end)
        )
      end
      vim.ui.select(s.names, list_picker(action), function(name)
        if action == "Rename" and name then
          return vim.ui.input(
            { prompt = "Rename: ", default = name },
            done(function(n)
              lists:rename(name, n)
            end)
          )
        end
        done(function(n)
          if action == "Activate" then
            s.active = n
          elseif action == "Delete" then
            lists:rename(n)
          elseif action == "Commit" then
            lists:commit(n)
          elseif action == "Shelve" then
            lists:shelve(n)
          end
        end)(name)
      end)
    end
  )
end
return M
