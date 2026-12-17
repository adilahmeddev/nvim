return {
  { 'esmuellert/codediff.nvim', cmd = 'CodeDiff' },
  {
    dir = vim.fn.stdpath 'config' .. '/vendor/neogit',
    name = 'neogit',
    cmd = 'Neogit',
    dependencies = { 'esmuellert/codediff.nvim', 'nvim-telescope/telescope.nvim' },
    opts = {},
    keys = {
      { '<leader>gs', '<cmd>Telescope git_stash<cr>', desc = 'Stash' },
      { '<leader>gl', '<cmd>Neotree float git_status<cr>', desc = 'Local changes' },
      { '<leader>gg', '<cmd>Neogit<cr>', desc = 'Git window' },
      { '<leader>gc', '<cmd>Neogit commit<cr>', desc = 'Commit' },
      { '<leader>gd', '<cmd>CodeDiff<cr>', desc = 'Diff working tree' },
      { '<leader>gh', '<cmd>CodeDiff history %<cr>', desc = 'File history' },
      { '<leader>gb', '<cmd>Telescope git_branches<cr>', desc = 'Branches' },
    },
  },
}
