return {
  {
    dir = vim.fn.stdpath 'config' .. '/vendor/trouble.nvim',
    name = 'trouble.nvim',
    cmd = 'Trouble',
    opts = {},
    keys = {
      { '<leader>xx', '<cmd>Trouble diagnostics toggle<cr>', desc = 'Problems (project)' },
      { '<leader>xX', '<cmd>Trouble diagnostics toggle filter.buf=0<cr>', desc = 'Problems (file)' },
      { '<leader>xs', '<cmd>Trouble symbols toggle focus=false<cr>', desc = 'Structure' },
      { '<leader>xu', '<cmd>Trouble lsp_references toggle<cr>', desc = 'Find usages' },
      { '<leader>xc', '<cmd>Trouble lsp_incoming_calls toggle<cr>', desc = 'Call hierarchy' },
      { '<leader>xt', '<cmd>Trouble todo toggle<cr>', desc = 'TODO' },
    },
  },
}
