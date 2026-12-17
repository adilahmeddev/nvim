local moon = { icon = '\u{f186}', color = '#f6c177', cterm_color = '222', name = 'Moon' }

return {
  {
    'nvim-tree/nvim-web-devicons',
    lazy = false,
    opts = {
      override_by_extension = { mn = moon },
    },
    config = function(_, opts)
      local devicons = require 'nvim-web-devicons'
      devicons.setup(opts)
      -- statuslines and tablines look icons up by filetype, not extension
      devicons.set_icon_by_filetype { moon = 'mn' }
    end,
  },
}
