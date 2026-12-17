return {
  {
    'mfussenegger/nvim-lint',
    ft = 'kotlin',
    config = function()
      local lint = require 'lint'
      lint.linters_by_ft.kotlin = { 'ktlint', 'detekt' }
      vim.api.nvim_create_autocmd({ 'BufEnter', 'BufWritePost' }, {
        pattern = { '*.kt', '*.kts' },
        callback = function()
          local installed = vim.tbl_filter(function(name)
            return vim.fn.executable(name) == 1
          end, lint.linters_by_ft.kotlin)
          if #installed > 0 then
            lint.try_lint(installed)
          end
        end,
      })
    end,
  },
}
