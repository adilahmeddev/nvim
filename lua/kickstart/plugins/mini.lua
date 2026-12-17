return {
  { -- Collection of various small independent plugins/modules
    'nvim-mini/mini.nvim',
    config = function()
      -- Better Around/Inside textobjects
      --
      -- Examples:
      --  - va)  - [V]isually select [A]round [)]paren
      --  - yinq - [Y]ank [I]nside [N]ext [Q]uote
      --  - ci'  - [C]hange [I]nside [']quote
      require('mini.ai').setup { n_lines = 500, mappings = { around_next = 'aN', inside_next = 'iN' } }

      -- Add/delete/replace surroundings (brackets, quotes, etc.)
      --
      -- - saiw) - [S]urround [A]dd [I]nner [W]ord [)]Paren
      -- - sd'   - [S]urround [D]elete [']quotes
      -- - sr)'  - [S]urround [R]eplace [)] [']
      require('mini.surround').setup()
      require('mini.tabline').setup()
      local status = require 'mini.statusline'
      status.setup {
        use_icons = vim.g.have_nerd_font,
        content = {
          active = function()
            local mode, hl = status.section_mode { trunc_width = 100 }
            return status.combine_groups {
              { hl = hl, strings = { mode } },
              { hl = 'MiniStatuslineDevinfo', strings = { status.section_git {}, status.section_diagnostics {}, status.section_lsp {} } },
              '%<',
              { hl = 'MiniStatuslineFilename', strings = { status.section_filename {} } },
              '%=',
              { hl = 'MiniStatuslineFileinfo', strings = { require('custom.run').status(), status.section_fileinfo {} } },
              { hl = hl, strings = { status.section_location {} } },
            }
          end,
        },
      }
      require('mini.bufremove').setup()
      require('custom.sessions').setup()
      local hipatterns = require 'mini.hipatterns'
      hipatterns.setup { highlighters = { hex_color = hipatterns.gen_highlighter.hex_color() } }

      require('mini.move').setup {
        mappings = {
          -- Move visual selection in Visual mode. Defaults are Alt (Meta) + hjkl.
          left = '<M-h>',
          right = '<M-l>',
          down = '<M-j>',
          up = '<M-k>',

          -- Move current line in Normal mode
          line_left = '<M-h>',
          line_right = '<M-l>',
          line_down = '<M-j>',
          line_up = '<M-k>',
        },
      }

      require('mini.indentscope').setup {}
      -- ... and there is more!
      --  Check out: https://github.com/nvim-mini/mini.nvim
    end,
  },
}
-- vim: ts=2 sts=2 sw=2 et
