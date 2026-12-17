local usage = require("trouble.usages")
local s = {
  section = { groups = { { fields = { "filename" }, format = "{filename}" } } },
  update = function() end,
  group_usages = true,
  usages = {},
}
for i, kind in ipairs({ "Declaration", "Write", "Read", "Import", "Unclassified" }) do
  local item = require("trouble.item").new({ filename = "file.lua", pos = { i, 0 }, source = "lsp", item = {} })
  item.usage = kind
  table.insert(s.usages, item)
end
local view = { sections = { s } }
usage.render(s)
assert(#s.items == 5)
usage.cycle(view)
assert(#s.items == 1 and s.items[1].usage == "Write")
usage.cycle(view)
assert(#s.items == 1 and s.items[1].usage == "Read")
usage.cycle(view)
assert(#s.items == 5)
print("Trouble filters passed")
