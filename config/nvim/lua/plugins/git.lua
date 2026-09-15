return {
  {
    'lewis6991/gitsigns.nvim',
    opts = {
      current_line_blame = false,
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
  {
    'folke/snacks.nvim',
    opts = { lazygit = {} },
    keys = {
      { '<leader>gg', function() Snacks.lazygit() end, desc = 'LazyGit' },
      { '<leader>gb', function() Snacks.picker.git_log_line() end, desc = 'Git Blame Line' },
      {
        '<leader>gf',
        function()
          -- log_file() passes the buffer name to `lazygit -f`, which filters the
          -- commit log to that path. A nameless buffer would filter on '' instead.
          if vim.api.nvim_buf_get_name(0) == '' then
            vim.notify('Current buffer has no file', vim.log.levels.WARN)
            return
          end

          Snacks.lazygit.log_file()
        end,
        desc = 'Git File History',
      },
    },
  },
}
