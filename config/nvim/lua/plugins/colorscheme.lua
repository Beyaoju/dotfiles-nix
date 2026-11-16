return {
  {
    'catppuccin/nvim',
    lazy = false,
    priority = 1000,
    name = 'catppuccin',
    config = function()
      local uname = vim.uv.os_uname()
      local transparent = uname.sysname == 'Darwin'
        or string.find(uname.sysname, 'Windows') ~= nil
        or string.find(uname.release, 'WSL') ~= nil

      require('catppuccin').setup({
        flavour = 'mocha',
        transparent_background = transparent,
        no_italic = true,
        lsp_styles = {
          underlines = {
            errors = { 'undercurl' },
            warnings = { 'undercurl' },
            information = { 'undercurl' },
            hints = { 'undercurl' },
          },
        },
        custom_highlights = function(colors)
          -- Make the dimmed directory path in the Snacks picker readable
          return { SnacksPickerDir = { fg = colors.overlay0 } }
        end,
      })

      vim.cmd('colorscheme catppuccin')
    end,
  },
}
