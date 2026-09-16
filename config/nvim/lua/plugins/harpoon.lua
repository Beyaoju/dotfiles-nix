-- mirrors LazyVim's `editor.harpoon2` extra. harpoon 2 lives on the `harpoon2`
-- branch: upstream never merged the rewrite into master, which is still v1.
return {
  {
    'ThePrimeagen/harpoon',
    branch = 'harpoon2',
    -- LazyVim's extra omits this because other LazyVim plugins already pull
    -- plenary in; nothing else here does, and harpoon/config.lua requires it.
    dependencies = { 'nvim-lua/plenary.nvim' },
    opts = {
      menu = {
        -- as in LazyVim: read once, when lazy.nvim first loads this spec
        width = vim.api.nvim_win_get_width(0) - 4,
      },
      settings = {
        save_on_toggle = true,
      },
    },
    keys = function()
      local keys = {
        {
          '<leader>H',
          function() require('harpoon'):list():add() end,
          desc = 'Harpoon File',
        },
        {
          '<leader>h',
          function()
            local harpoon = require('harpoon')
            harpoon.ui:toggle_quick_menu(harpoon:list())
          end,
          desc = 'Harpoon Quick Menu',
        },
      }

      for i = 1, 9 do
        table.insert(keys, {
          '<leader>' .. i,
          function() require('harpoon'):list():select(i) end,
          desc = 'Harpoon to File ' .. i,
        })
      end

      return keys
    end,
  },
}
