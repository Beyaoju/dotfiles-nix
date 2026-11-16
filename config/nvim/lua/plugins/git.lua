-- the lazygit and git-picker keymaps live in snacks.lua, with the rest of snacks
return {
  {
    'lewis6991/gitsigns.nvim',
    -- `keys` alone would make lazy.nvim hold the gutter signs back until one of
    -- the blame keys is pressed
    event = { 'BufReadPre', 'BufNewFile' },
    opts = {
      current_line_blame_opts = {
        delay = 300,
      },
    },
    keys = {
      {
        '<leader>gB',
        function()
          for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
            local buf = vim.api.nvim_win_get_buf(win)
            if vim.bo[buf].filetype == 'gitsigns-blame' then
              vim.api.nvim_win_close(win, true)
              return
            end
          end

          require('gitsigns').blame()
        end,
        desc = 'Toggle File Blame',
      },
      {
        '<leader>gl',
        function() require('gitsigns').toggle_current_line_blame() end,
        desc = 'Toggle Line Blame',
      },
    },
  },
}
