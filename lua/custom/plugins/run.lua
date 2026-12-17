local function nt(fn)
  return function()
    fn(require 'neotest')
  end
end

return {
  {
    'nvim-neotest/neotest',
    dependencies = {
      'mfussenegger/nvim-dap',
      'nvim-neotest/nvim-nio',
      { dir = vim.fn.stdpath 'config' .. '/vendor/neotest-zig', name = 'neotest-zig' },
      { dir = vim.fn.stdpath 'config' .. '/vendor/neotest-kotlin', name = 'neotest-kotlin' },
      'nvim-lua/plenary.nvim',
      'fredrikaverpil/neotest-golang',
    },
    keys = {
      { '<leader>nr', nt(function(n)
        n.run.run()
      end), desc = 'Run nearest test' },
      { '<leader>np', nt(function(n)
        n.run.run(require('custom.project').root())
      end), desc = 'Run project tests' },
      { '<leader>nf', nt(function(n)
        n.run.run(vim.fn.expand '%')
      end), desc = 'Run tests in file' },
      { '<leader>nd', nt(function(n)
        n.run.run { strategy = 'dap' }
      end), desc = 'Debug nearest test' },
      { '<leader>ns', nt(function(n)
        n.summary.toggle()
      end), desc = 'Test tree' },
      { '<leader>no', nt(function(n)
        n.output_panel.toggle()
      end), desc = 'Test output' },
    },
    config = function()
      -- Neovim 0.13 returns forward slashes from :p and vim.fs.joinpath on Windows.
      -- Discovery and save events must use the same separator for parent lookups.
      if vim.fn.has 'win32' == 1 and vim.fn.fnamemodify('.', ':p'):find '/' then
        local files = require 'neotest.lib.file'
        files.sep, files.path.sep = '/', '/'
      end
      require('neotest').setup {
        consumers = { history = require('file_history.project').consumer },
        adapters = { require 'neotest-zig', require 'neotest-kotlin', require 'rustaceanvim.neotest', require 'neotest-golang' {} },
      }
    end,
  },
  {
    'stevearc/overseer.nvim',
    cmd = { 'OverseerRun', 'OverseerToggle', 'OverseerShell' },
    opts = {},
    keys = {
      {
        '<leader>or',
        function()
          require('custom.run').run 'choose'
        end,
        desc = 'Run configuration',
      },
      {
        '<leader>oo',
        function()
          require('custom.run').run 'run'
        end,
        desc = 'Run current',
      },
      {
        '<leader>od',
        function()
          require('custom.run').run 'debug'
        end,
        desc = 'Debug current',
      },
      { '<leader>ot', '<cmd>OverseerToggle<cr>', desc = 'Run window' },
    },
  },
}
