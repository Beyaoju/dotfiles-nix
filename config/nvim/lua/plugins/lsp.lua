-- `grr` can hide test/spec files, toggled at runtime by <leader>tt
local hide_tests = true

return {
  {
    'mason-org/mason.nvim',
    opts = {}, -- dependency refs never call setup(), so this spec has to stay
  },
  {
    'neovim/nvim-lspconfig',
    config = function()
      -- upstream's lua_ls config has no Neovim runtime awareness (it only ships
      -- as a doc comment), so without this every `vim.*` is an undefined global
      vim.lsp.config('lua_ls', {
        on_init = function(client)
          -- a project with its own .luarc.json knows better; leave it alone
          local folder = client.workspace_folders and client.workspace_folders[1]
          if
            folder
            and folder.name ~= vim.fn.stdpath('config')
            and (vim.uv.fs_stat(folder.name .. '/.luarc.json') or vim.uv.fs_stat(folder.name .. '/.luarc.jsonc'))
          then
            return
          end

          client.config.settings.Lua = vim.tbl_deep_extend('force', client.config.settings.Lua, {
            runtime = {
              version = 'LuaJIT',
              path = { 'lua/?.lua', 'lua/?/init.lua' },
            },
            -- snacks.nvim injects this global at runtime; lua_ls can't see it
            diagnostics = { globals = { 'Snacks' } },
            workspace = {
              checkThirdParty = false,
              -- just VIMRUNTIME, not all of 'runtimepath' -- the latter drags in
              -- every plugin and makes editing this config crawl
              library = { vim.env.VIMRUNTIME },
            },
          })
        end,
        settings = { Lua = {} },
      })

      -- these render through the Snacks picker, but they are LSP navigation, so
      -- they belong here. plain keymap.set rather than a lazy.nvim `keys` table:
      -- `keys` on this spec would turn lspconfig itself into a lazy plugin and
      -- no server would attach until one of them was pressed.
      vim.keymap.set('n', 'gd', function()
        Snacks.picker.lsp_definitions()
      end, { desc = 'Goto Definition' })

      vim.keymap.set('n', 'grr', function()
        Snacks.picker.lsp_references({
          transform = function(item)
            if not hide_tests then return true end
            return not (item.file:match('%.test%.') or item.file:match('%.spec%.'))
          end,
        })
      end, { desc = 'Goto References' })

      vim.keymap.set('n', '<leader>tt', function()
        hide_tests = not hide_tests
        vim.notify('grr: test/spec files ' .. (hide_tests and 'hidden' or 'shown'))
      end, { desc = 'Toggle test files in References' })
    end,
  },
  {
    'mason-org/mason-lspconfig.nvim',
    -- declaring both deps is what guarantees mason + lspconfig load first,
    -- so the lua_ls config above is registered before automatic_enable runs
    dependencies = {
      'mason-org/mason.nvim',
      'neovim/nvim-lspconfig',
    },
    opts = {
      ensure_installed = {
        'bashls',
        'cssls',
        'docker_language_server',
        'eslint',
        'html',
        'jsonls',
        'lua_ls',
        'prismals',
        'tailwindcss',
        'vtsls',
        'yamlls',
      },
      automatic_enable = true, -- already the default; kept explicit
    },
  },
  {
    -- completion: its main source is the LSP, so it sits with the LSP setup
    'saghen/blink.cmp',
    version = '*',
    opts = {
      keymap = {
        preset = 'default',
        ['<CR>'] = { 'accept', 'fallback' },
      },
      appearance = { nerd_font_variant = 'mono' },
      sources = { default = { 'lsp', 'path', 'buffer', 'snippets' } },
      completion = { documentation = { auto_show = true } },
    },
  },
}
