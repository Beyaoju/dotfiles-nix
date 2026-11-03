return {
  {
    -- the `main` branch, built by Nix together with its grammars and queries
    -- (treesitterBundle in modules/home.nix). its own installer fetches GitHub
    -- source tarballs, which the corporate proxy answers with a 403 block page,
    -- so :TSInstall and :TSUpdate fail here; add languages in home.nix instead
    dir = vim.fn.stdpath('data') .. '/nix/nvim-treesitter',
    name = 'nvim-treesitter',
    lazy = false, -- upstream does not support lazy-loading
    config = function()
      vim.api.nvim_create_autocmd('FileType', {
        group = vim.api.nvim_create_augroup('treesitter_start', { clear = true }),
        callback = function(args)
          local lang = vim.treesitter.language.get_lang(args.match)
          -- filetypes without a parser keep regex syntax highlighting
          if lang and vim.treesitter.language.add(lang) then
            vim.treesitter.start(args.buf, lang)
          end
        end,
        desc = 'Highlight with treesitter when a parser exists',
      })
    end,
  },
}
