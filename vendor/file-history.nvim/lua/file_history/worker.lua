local store = dofile(vim.fs.dirname(arg[0]) .. '/store.lua')
local config = vim.json.decode(arg[1])
store.capture(config)
