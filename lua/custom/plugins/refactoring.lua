local function workspace(action)
  return function()
    require('refactoring.workspace').guard(require('refactoring.' .. action).run)()
  end
end
local function rf(name)
  return function()
    return require('refactoring')[name]()
  end
end

return {
  {
    dir = vim.fn.stdpath 'config' .. '/vendor/refactoring.nvim',
    name = 'refactoring.nvim',
    dependencies = not vim.async and { 'lewis6991/async.nvim' } or {},
    opts = {},
    lazy = false,
    keys = {
      { '<leader>rd', workspace 'safe_delete', desc = 'Safe delete' },
      { '<leader>rs', workspace 'signature', desc = 'Change signature' },
      { '<leader>rt', workspace 'move', mode = { 'n', 'x' }, desc = 'Move declaration' },
      { '<leader>rv', rf 'extract_var', mode = { 'n', 'x' }, expr = true, desc = 'Extract variable' },
      { '<leader>rm', rf 'extract_func', mode = { 'n', 'x' }, expr = true, desc = 'Extract method' },
      { '<leader>ri', rf 'inline_var', mode = { 'n', 'x' }, expr = true, desc = 'Inline variable' },
      { '<leader>rr', rf 'select_refactor', mode = { 'n', 'x' }, desc = 'Refactor this' },
    },
  },
  {
    'MagicDuck/grug-far.nvim',
    cmd = 'GrugFar',
    opts = {},
    keys = { { '<leader>sR', '<cmd>GrugFar<cr>', desc = 'Replace in files' } },
  },
}
