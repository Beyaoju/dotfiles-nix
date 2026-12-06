return {
  {
    'nvim-lualine/lualine.nvim',
    dependencies = { 'nvim-tree/nvim-web-devicons' },
    opts = {
      options = {
        theme = 'catppuccin-nvim',
        globalstatus = true,
      },
      sections = {
        lualine_c = {
          { 'filename', path = 1, shorting_target = 0 },
        },
      },
    },
  },
  {
    'folke/which-key.nvim',
    event = 'VeryLazy',
    opts = { -- popup that shows what my leader keys do
      spec = {
        { '<leader>g', group = 'git' },
        { '<leader>m', group = 'noice' },
        { '<leader>t', group = 'test/terminal' },
      },
    },
  },
  {
    'folke/noice.nvim',
    event = 'VeryLazy',
    -- nui.nvim comes along automatically: noice ships a lazy.lua declaring it
    opts = {
      lsp = {
        override = {
          ['vim.lsp.util.convert_input_to_markdown_lines'] = true,
          ['vim.lsp.util.stylize_markdown'] = true,
        },
      },
      routes = {
        {
          -- write/undo chatter goes to the small corner view instead of a popup
          filter = {
            event = 'msg_show',
            any = {
              { find = '%d+L, %d+B' },
              { find = '; after #%d+' },
              { find = '; before #%d+' },
            },
          },
          view = 'mini',
        },
      },
      presets = {
        bottom_search = true, -- / and ? stay on the bottom line
        command_palette = true, -- completion menu docks under the : popup
        long_message_to_split = true,
      },
    },
    -- LazyVim puts these under <leader>sn, but <leader>s is Snacks grep here,
    -- so the prefix would stall every search by 'timeoutlen'. <leader>m is free.
    keys = {
      {
        '<S-Enter>',
        function() require('noice').redirect(vim.fn.getcmdline()) end,
        mode = 'c',
        desc = 'Redirect Cmdline',
      },
      { '<leader>ml', function() require('noice').cmd('last') end, desc = 'Noice Last Message' },
      { '<leader>mh', function() require('noice').cmd('history') end, desc = 'Noice History' },
      { '<leader>ma', function() require('noice').cmd('all') end, desc = 'Noice All' },
      { '<leader>md', function() require('noice').cmd('dismiss') end, desc = 'Dismiss All' },
      { '<leader>mp', function() require('noice').cmd('pick') end, desc = 'Noice Picker' },
      {
        '<c-f>',
        function()
          if not require('noice.lsp').scroll(4) then return '<c-f>' end
        end,
        silent = true,
        expr = true,
        desc = 'Scroll Forward',
        mode = { 'i', 'n', 's' },
      },
      {
        '<c-b>',
        function()
          if not require('noice.lsp').scroll(-4) then return '<c-b>' end
        end,
        silent = true,
        expr = true,
        desc = 'Scroll Backward',
        mode = { 'i', 'n', 's' },
      },
    },
    config = function(_, opts)
      -- noice replays messages from before it loaded, which is noisy while
      -- lazy.nvim is still installing plugins
      if vim.o.filetype == 'lazy' then
        vim.cmd([[messages clear]])
      end
      require('noice').setup(opts)
    end,
  },
}
