return {
  {
    dir = vim.fn.stdpath 'config' .. '/vendor/file-history.nvim',
    name = 'file-history.nvim',
    main = 'file_history.project',
    lazy = false,
    opts = { days = 30, limit = 1024 * 1024 },
    keys = {
      {
        '<leader>lf',
        function()
          require('file_history.project').open 'file'
        end,
        desc = 'File history',
      },
      {
        '<leader>ld',
        function()
          require('file_history.project').open 'folder'
        end,
        desc = 'Folder history',
      },
      {
        '<leader>lp',
        function()
          require('file_history.project').open 'project'
        end,
        desc = 'Project history',
      },
      {
        '<leader>ll',
        function()
          vim.ui.input({ prompt = 'Label: ' }, function(name)
            if name and name ~= '' then
              require('file_history.project').record(name)
            end
          end)
        end,
        desc = 'Label project state',
      },
    },
  },
}
