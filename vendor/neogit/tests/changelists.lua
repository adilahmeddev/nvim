local lists = require("neogit.changelists")
local root = vim.fn.tempname()
vim.fn.mkdir(root, "p")
local function git(...)
  local r = vim.system({ "git", "-C", root, ... }, { text = true }):wait()
  assert(r.code == 0, r.stderr)
  return vim.trim(r.stdout)
end
git("init", "-q")
git("config", "user.name", "Test")
git("config", "user.email", "test@example.invalid")
for _, name in ipairs { "one", "two" } do
  vim.fn.writefile({ "base" }, root .. "/" .. name)
end
git("add", ".")
git("-c", "user.name=Test", "-c", "user.email=test@example.invalid", "commit", "-qm", "base")
for _, name in ipairs { "one", "two" } do
  vim.fn.writefile({ name }, root .. "/" .. name)
end
git("add", "two")
local state = {
  unstaged = { items = { { name = "one" } } },
  staged = { items = { { name = "two" } } },
  untracked = {
    items = {},
  },
}
local l = lists.load(root)
l:sync(state)
l:add("Work")
l.state.files.one = "Work"
l:save()
l = lists.load(root)
assert(l.state.files.one == "Work" and l.state.files.two == "Default")
l:shelve("Work")
assert(git("diff", "--cached", "--name-only") == "two")
assert(git("stash", "show", "--name-only") == "one")
assert(vim.fn.readfile(root .. "/one")[1] == "base")
l:unshelve(vim.tbl_keys(l.state.shelves)[1])
assert(vim.fn.readfile(root .. "/one")[1] == "one")
assert(git("diff", "--cached", "--name-only") == "two")
-- Staged content can differ from both HEAD and the working copy.
for _, content in ipairs { "partial", "base" } do
  vim.fn.writefile({ "staged" }, root .. "/one")
  git("add", "one")
  vim.fn.writefile({ content }, root .. "/one")
  vim.fn.writefile({ "extra" }, root .. "/new file")
  l.state.files["new file"] = "Work"
  l:shelve("Work")
  assert(git("diff", "--cached", "--name-only") == "two")
  assert(git("show", "stash^2:one") == "staged")
  assert(git("show", "stash^2:two") == "base")
  assert(vim.fn.filereadable(root .. "/new file") == 0)
  l:unshelve(vim.tbl_keys(l.state.shelves)[1])
  assert(git("show", ":one") == "staged")
  assert(git("show", ":two") == "two")
  assert(vim.fn.readfile(root .. "/one")[1] == content)
  assert(vim.fn.readfile(root .. "/new file")[1] == "extra")
end
l:rename("Work", "Renamed")
assert(l.state.files.one == "Renamed")
l:rename("Renamed")
assert(l.state.files.one == "Default")
state.unstaged.items = {}
l:sync(state)
assert(not l.state.files.one)
print("Changelists passed")
