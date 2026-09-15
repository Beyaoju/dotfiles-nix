-- snacks.nvim is one plugin providing several features; keeping every snacks
-- spec here means one file answers "what does snacks do in this config?"
return {
  {
    'folke/snacks.nvim',
    priority = 1000,
    lazy = false,
    opts = {
      -- the neovim logo, from typecraft-dev/dotfiles. the diagonals are
      -- Powerline Extra glyphs (U+E0B8/BA/BC/BE), so this needs the Nerd Font
      -- that config/ghostty/config already sets.
      dashboard = {
        enabled = true,
        preset = {
          header = [[
                                                                     
       ████ ██████           █████      ██                     
      ███████████             █████                             
      █████████ ███████████████████ ███   ███████████   
     █████████  ███    █████████████ █████ ██████████████   
    █████████ ██████████ █████████ █████ █████ ████ █████   
  ███████████ ███    ███ █████████ █████ █████ ████ █████  
 ██████  █████████████████████ ████ █████ █████ ████ ██████ 
          ]],
        },
      },
      picker = {
        enabled = true,
        sources = {
          explorer = {
            hidden = true,
            ignored = true,
            layout = {
              layout = {
                position = 'right',
              },
            },
          },
        },
      },
      explorer = { enabled = true },
      notifier = { enabled = true },
      input = { enabled = true },
      lazygit = {},
    },
    keys = {
      { '<leader>e', function() Snacks.explorer() end, desc = 'File Explorer' },
      { '<leader>f', function() Snacks.picker.files() end, desc = 'Find Files' },
      { '<leader>s', function() Snacks.picker.grep() end, desc = 'Search Text' },
      { '<leader>b', function() Snacks.picker.buffers() end, desc = 'Buffers' },
      { '<C-/>', function() Snacks.terminal() end, desc = 'Toggle Terminal', mode = { 'n', 't' } },
      { '<C-_>', function() Snacks.terminal() end, desc = 'which_key_ignore', mode = { 'n', 't' } },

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
