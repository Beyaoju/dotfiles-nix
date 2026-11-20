return {
  {
    -- replaces tpope/vim-surround. LazyVim's mappings: the `gs` prefix keeps
    -- normal-mode `s`/`S` (substitute) intact, unlike mini's own `sa`/`sd` defaults.
    'echasnovski/mini.surround',
    version = '*',
    opts = {
      mappings = {
        add = 'gsa',            -- gsaiw" -> surround inner word with quotes
        delete = 'gsd',         -- gsd"
        replace = 'gsr',        -- gsr"'
        find = 'gsf',           -- find surrounding to the right
        find_left = 'gsF',      -- find surrounding to the left
        highlight = 'gsh',      -- highlight surrounding
        update_n_lines = 'gsn', -- change how far mini.surround searches
      },
    },
    -- lazy.nvim only loads the plugin once one of these is pressed, so the
    -- mappings have to be declared here as well as configured above.
    keys = {
      { 'gsa', desc = 'Add Surrounding', mode = { 'n', 'v' } },
      { 'gsd', desc = 'Delete Surrounding' },
      { 'gsr', desc = 'Replace Surrounding' },
      { 'gsf', desc = 'Find Right Surrounding' },
      { 'gsF', desc = 'Find Left Surrounding' },
      { 'gsh', desc = 'Highlight Surrounding' },
      { 'gsn', desc = 'Update `n_lines`' },
    },
  },
  {
    -- auto-closes (), [], {}, quotes and backticks as they are typed
    'echasnovski/mini.pairs',
    version = '*',
    event = 'VeryLazy',
    opts = {
      -- same modes as LazyVim: pair in insert and on the `:` command line,
      -- but not in terminal buffers, where the shell owns the input
      modes = { insert = true, command = true, terminal = false },
    },
  },
  {
    'stevearc/conform.nvim',
    opts = {
      formatters_by_ft = {
        javascript = { 'prettier' },
        javascriptreact = { 'prettier' },
        typescript = { 'prettier' },
        typescriptreact = { 'prettier' },
        json = { 'prettier' },
        css = { 'prettier' },
        html = { 'prettier' },
      },
      format_on_save = { timeout_ms = 2000, lsp_format = 'fallback' },
    },
  },
}
