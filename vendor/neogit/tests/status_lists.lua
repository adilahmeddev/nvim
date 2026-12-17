local cwd = vim.uv.cwd()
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
for _, name in ipairs { "one", "two", "three" } do
  vim.fn.writefile({ "base" }, root .. "/" .. name)
end
vim.fn.writefile({ "original" }, root .. "/original")
git("add", ".")
git("commit", "-qm", "base")
for _, name in ipairs { "one", "two", "three" } do
  vim.fn.writefile({ name }, root .. "/" .. name)
end
git("add", "two")
git("mv", "original", "renamed")
vim.fn.writefile({ "new" }, root .. "/new file")
vim.cmd.cd(root)
require("lazy").load { plugins = { "neogit" } }
-- This fixture drives refresh directly and checks the index immediately after the commit.
-- Prevent an asynchronous second refresh from racing teardown of the temporary repository.
require("neogit.config").values.filewatcher.enabled = false
local lists = require("neogit.changelists").load(root)
lists:add("Feature")
lists.state.files.one = "Feature"
lists.state.files.renamed = "Feature"
lists.state.files["new file"] = "Feature"
lists:save()
require("neogit").open { cwd = root }
local function status()
  return table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
end
assert(
  vim.wait(8000, function()
    return status():find("Feature", 1, true)
  end, 100),
  status()
)
assert(status():find("Feature %(1%)") and status():find("Default %* %(1%)"), status())
assert(vim.fn.maparg(" gm", "n") ~= "")
assert(vim.fn.maparg(" gL", "n") ~= "")
-- Replace only the interactive editor, preserving the production path selection.
local client = require("neogit.client")
local wrapped = client.wrap
local done
client.wrap = function(cmd)
  local res = cmd.args("-m", "Feature").call()
  done = res:success()
end
lists = require("neogit.changelists").load(root)
assert(
  lists.state.renamed.original == nil and lists.state.renamed.renamed == "original",
  vim.inspect(lists.state)
)
lists:commit("Feature")
assert(vim.wait(8000, function()
  return done ~= nil
end) and done)
client.wrap = wrapped
assert(git("diff", "--cached", "--name-only") == "two")
assert(git("diff", "--name-only") == "three")
local committed = git("show", "--no-renames", "--name-only", "--format=", "HEAD")
assert(committed:gsub("\r", "") == "new file\none\noriginal\nrenamed", committed)
require("neogit.buffers.status").instance(root):close()
vim.cmd.cd(cwd)
-- Drain pending Git and buffer-detach callbacks before exiting the test process.
vim.wait(500)
print("Neogit commit passed")
