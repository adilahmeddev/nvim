return {
  { 'Bekaboo/dropbar.nvim', lazy = false },
  { 'nvim-treesitter/nvim-treesitter-context', event = 'BufReadPost', opts = { max_lines = 5 } },
  {
    'folke/snacks.nvim',
    priority = 1000,
    lazy = false,
    opts = { input = { enabled = true } },
    keys = {
      {
        '<leader>tt',
        function()
          Snacks.terminal.toggle()
        end,
        desc = 'Terminal',
      },
      {
        '<leader>.',
        function()
          Snacks.scratch()
        end,
        desc = 'Scratch file',
      },
      {
        '<leader>tz',
        function()
          Snacks.zen()
        end,
        desc = 'Distraction-free mode',
      },
    },
  },
}
