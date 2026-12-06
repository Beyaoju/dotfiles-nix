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

      -- vtsls exposes VSCode's TypeScript settings tree, so these are the
      -- `typescript.*`/`javascript.*` keys, not tsserver's own `includeInlay*`
      -- preference names. the same table applies to both languages.
      local ts_settings = {
        tsserver = {
          -- tsserver defaults to roughly 3GB and starts dropping requests on a
          -- large monorepo well before it actually OOMs
          maxTsServerMemory = 12288,
        },
        suggest = {
          -- accepting a function completion fills in its parens and arguments
          completeFunctionCalls = true,
          -- on by default, but he sets it explicitly and it is the one
          -- completion behaviour worth never losing to a default change
          autoImports = true,
        },
        inlayHints = {
          -- these two are `suppressWhen...`, the inverse of tsserver's
          -- `...WhenArgumentMatchesName`. false means "show the hint anyway".
          parameterNames = { enabled = 'all', suppressWhenArgumentMatchesName = false },
          variableTypes = { enabled = true, suppressWhenTypeMatchesName = false },
          parameterTypes = { enabled = true },
          propertyDeclarationTypes = { enabled = true },
          functionLikeReturnTypes = { enabled = true },
          enumMemberValues = { enabled = true },
        },
        format = {
          -- only ever reached through conform's `lsp_format = 'fallback'`,
          -- since prettier owns these filetypes whenever a project configures it
          semicolons = 'insert',
          insertSpaceAfterOpeningAndBeforeClosingEmptyBraces = true,
        },
      }

      vim.lsp.config('vtsls', {
        settings = {
          typescript = ts_settings,
          javascript = ts_settings,
        },
      })

      vim.lsp.config('rust_analyzer', {
        settings = {
          ['rust-analyzer'] = {
            -- run clippy instead of plain `cargo check` on save, so its lints
            -- show up as diagnostics alongside the compiler's own errors
            check = { command = 'clippy' },
          },
        },
      })

      -- the settings above only decide which hints the server sends; Neovim
      -- renders none of them until inlay hints are switched on for the buffer
      vim.api.nvim_create_autocmd('LspAttach', {
        group = vim.api.nvim_create_augroup('lsp-inlay-hints', { clear = true }),
        callback = function(event)
          local client = vim.lsp.get_client_by_id(event.data.client_id)
          if client and client:supports_method('textDocument/inlayHint') then
            vim.lsp.inlay_hint.enable(true, { bufnr = event.buf })
          end
        end,
      })

      vim.keymap.set(
        'n',
        '<leader>ih',
        function()
          vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = 0 }), { bufnr = 0 })
        end,
        { desc = 'Toggle Inlay Hints' }
      )

      -- these render through the Snacks picker, but they are LSP navigation, so
      -- they belong here. plain keymap.set rather than a lazy.nvim `keys` table:
      -- `keys` on this spec would turn lspconfig itself into a lazy plugin and
      -- no server would attach until one of them was pressed.
      vim.keymap.set(
        'n',
        'gd',
        function()
          Snacks.picker.lsp_definitions()
        end,
        { desc = 'Goto Definition' }
      )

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
        'rust_analyzer',
        'tailwindcss',
        'vtsls',
        'yamlls',
      },
    },
  },
  {
    -- completion: its main source is the LSP, so it sits with the LSP setup
    'saghen/blink.cmp',
    version = '*',
    opts = {
      keymap = { ['<CR>'] = { 'accept', 'fallback' } },
      completion = { documentation = { auto_show = true } },
    },
  },
}
