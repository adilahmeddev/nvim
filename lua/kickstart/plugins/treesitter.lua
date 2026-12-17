return {
  { -- Parser installation (highlight/indent are built-in in 0.12)
    'nvim-treesitter/nvim-treesitter',
    branch = 'main',
    lazy = false,
    build = ':TSUpdate',
    config = function()
      local grammar = vim.fs.normalize(vim.env.MOON_GRAMMAR or '~/dev/moon/editors/tree-sitter-moon')
      if not vim.env.MOON_GRAMMAR and not vim.uv.fs_stat(grammar) then
        grammar = vim.fs.normalize '~/dev/moon-zig-base/editors/tree-sitter-moon'
      end
      local languages = {
        'rust',
        'zig',
        'go',
        'gomod',
        'kotlin',
        'typescript',
        'tsx',
        'javascript',
        'python',
        'c',
        'cpp',
        'json',
        'toml',
        'yaml',
        'bash',
        'fish',
        'powershell',
        'swift',
        'slint',
        'just',
        'xml',
      }
      if vim.uv.fs_stat(grammar .. '/src/parser.c') then
        vim.api.nvim_create_autocmd('User', {
          pattern = 'TSUpdate',
          callback = function()
            require('nvim-treesitter.parsers').moon = { install_info = { path = grammar, queries = 'queries' } }
          end,
        })
        table.insert(languages, 'moon')
      end
      require('nvim-treesitter').install(languages)
      vim.api.nvim_create_autocmd('FileType', {
        callback = function(args)
          pcall(vim.treesitter.start, args.buf)
        end,
      })
    end,
    -- Incremental selection is built-in in 0.12:
    --   In visual mode: `an` to expand, `in` to shrink, `]n`/`[n` for siblings
  },
}
-- vim: ts=2 sts=2 sw=2 et
