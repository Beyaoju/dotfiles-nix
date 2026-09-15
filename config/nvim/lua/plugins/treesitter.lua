return {
  {
    'nvim-treesitter/nvim-treesitter',
    -- `master`, not `main`: the rewrite on `main` fetches grammars as GitHub
    -- source tarballs, and the corporate proxy answers those with a 403 block
    -- page. `master` can clone instead -- see prefer_git below.
    branch = 'master',
    lazy = false, -- upstream does not support lazy-loading
    build = ':TSUpdate',
    opts = {
      -- nvim 0.12 bundles only c, lua, markdown, markdown_inline, query, vim,
      -- and vimdoc, so everything else has to be built locally
      ensure_installed = {
        'bash',
        'css',
        'diff',
        'dockerfile',
        'gitcommit',
        'go',
        'html',
        'javascript',
        'jsdoc',
        'json',
        'jsonc',
        'lua',
        'luadoc',
        'markdown',
        'markdown_inline',
        'nix',
        'prisma',
        'query',
        'regex',
        'toml',
        'tsx',
        'typescript',
        'vim',
        'vimdoc',
        'yaml',
      },
      highlight = { enable = true },
      -- installs run one at a time. the default async path interleaves the
      -- per-parser command chains, and two parsers from one upstream repo
      -- (tsx and typescript share tree-sitter-typescript) reliably lose the
      -- race, leaving git checking out a clone that isn't there yet
      sync_install = true,
      -- opening an unlisted filetype would otherwise trigger a fetch that the
      -- proxy blocks, turning every stray file into an error popup
      auto_install = false,
    },
    config = function(_, opts)
      -- clone grammars over git instead of downloading source tarballs; the
      -- archive endpoints (github.com/*/archive/* and codeload) are blocked,
      -- while plain git fetches and release assets are allowed
      require('nvim-treesitter.install').prefer_git = true
      require('nvim-treesitter.configs').setup(opts)
    end,
  },
}
