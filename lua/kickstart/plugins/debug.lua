local function dap(method)
  return function()
    require('dap')[method]()
  end
end

return {
  {
    'mfussenegger/nvim-dap',
    dependencies = {
      'leoluz/nvim-dap-go',
      'mfussenegger/nvim-dap-python',
      { 'igorlfs/nvim-dap-view', version = '1.*', opts = { auto_toggle = true, virtual_text = { enabled = true } } },
    },
    keys = {
      { '<leader>db', dap 'toggle_breakpoint', desc = 'Toggle breakpoint' },
      { '<leader>dc', dap 'continue', desc = 'Debug or resume' },
      { '<leader>do', dap 'step_over', desc = 'Step over' },
      { '<leader>di', dap 'step_into', desc = 'Step into' },
      { '<leader>dO', dap 'step_out', desc = 'Step out' },
      { '<leader>dx', dap 'terminate', desc = 'Stop' },
      { '<leader>dw', '<cmd>DapViewWatch<cr>', desc = 'Add watch' },
      { '<leader>dv', '<cmd>DapViewToggle<cr>', desc = 'Debug window' },
    },
    config = function()
      local d = require 'dap'
      local function adapter(exe, windows)
        local path = vim.fn.stdpath 'data' .. '/mason/packages/' .. windows
        return vim.fn.has 'win32' == 1 and vim.uv.fs_stat(path) and path or exe
      end
      require('dap-go').setup { delve = { path = adapter('dlv', 'delve/dlv.exe') } }
      local python = vim.fn.stdpath 'data' .. '/mason/packages/debugpy/venv/' .. (vim.fn.has 'win32' == 1 and 'Scripts/python.exe' or 'bin/python')
      require('dap-python').setup(python)
      d.adapters.codelldb =
        { type = 'executable', command = adapter('codelldb', 'codelldb/extension/adapter/codelldb.exe'), detached = vim.fn.has 'win32' == 0 }
      local launch = {
        {
          name = 'Launch executable',
          type = 'codelldb',
          request = 'launch',
          program = function()
            local co = coroutine.running()
            vim.ui.input(
              { prompt = 'Executable', default = vim.fn.getcwd() .. '/', completion = 'file' },
              vim.schedule_wrap(function(path)
                coroutine.resume(co, path and path ~= '' and path or d.ABORT)
              end)
            )
            return coroutine.yield()
          end,
          cwd = '${workspaceFolder}',
        },
      }
      d.configurations.zig, d.configurations.c, d.configurations.cpp = launch, launch, launch
    end,
  },
}
