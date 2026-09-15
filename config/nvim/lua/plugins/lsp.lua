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
}
