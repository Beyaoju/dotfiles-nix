{
  config,
  inputs,
  lib,
  pkgs,
  username,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) system;
  homeDirectory = if pkgs.stdenv.isDarwin then "/Users/${username}" else "/home/${username}";
  dotfiles = "${homeDirectory}/.dotfiles";

  # nvim-treesitter's `main` branch installs grammars by downloading GitHub
  # source tarballs, which managed networks block, so Nix builds the plugin,
  # its grammars, and their queries instead. Grammars update with nixpkgs.
  treesitter = pkgs.vimPlugins.nvim-treesitter;
  treesitterLanguages = [
    "bash"
    "css"
    "diff"
    "dockerfile"
    "gitcommit"
    "go"
    "html"
    "javascript"
    "jsdoc"
    "json"
    "lua"
    "luadoc"
    "markdown"
    "markdown_inline"
    "nix"
    "prisma"
    "query"
    "regex"
    "rust"
    "toml"
    "tsx"
    "typescript"
    "vim"
    "vimdoc"
    "yaml"
  ];
  # tsx highlighting, for example, inherits from the typescript, jsx, and ecma
  # queries, so each language pulls in the queries it builds on
  treesitterQueries =
    lang:
    [ treesitter.queries.${lang} ]
    ++ lib.concatMap treesitterQueries (treesitter.queries.${lang}.requires or [ ]);
  treesitterBundle = pkgs.symlinkJoin {
    name = "nvim-treesitter-bundle";
    paths = [
      treesitter
    ]
    ++ map (lang: treesitter.parsers.${lang}) treesitterLanguages
    ++ lib.unique (lib.concatMap treesitterQueries treesitterLanguages);
  };

  # Only skills authored here are linked. Skills that tools install themselves
  # (plannotator, visual-explainer, rex, twg) stay local and are not tracked.
  agentSkills = lib.attrNames (
    lib.filterAttrs (_: type: type == "directory") (builtins.readDir ../agents/skills)
  );
  agentSkillDirs = [
    ".agents/skills"
    ".claude/skills"
  ];
  agentSkillLinks = lib.listToAttrs (
    lib.concatMap (
      dir:
      map (
        name:
        lib.nameValuePair "${dir}/${name}" {
          source = config.lib.file.mkOutOfStoreSymlink "${dotfiles}/agents/skills/${name}";
          # Home Manager backs up existing files but refuses to replace a
          # symlink it does not own, and both directories already hold such
          # links at these names.
          force = true;
        }
      ) agentSkills
    ) agentSkillDirs
  );
in
{
  home = {
    inherit homeDirectory username;
    stateVersion = "26.05";

    packages = [
      inputs.home-manager.packages.${system}.home-manager
      # Runs the checkout's script directly, so edits to it need no rebuild.
      (pkgs.writeShellScriptBin "dot" ''exec "${dotfiles}/bin/dot" "$@"'')
      pkgs.curl
      pkgs.fd
      pkgs.fzf
      pkgs.gnutar
      pkgs.gzip
      pkgs.jq
      pkgs.lazygit
      pkgs.nodejs
      pkgs.prettier
      pkgs.ripgrep
      pkgs.rustup
      pkgs.unzip
    ]
    ++ lib.optionals pkgs.stdenv.isLinux [
      inputs.herdr.packages.${system}.default
      pkgs.git
      pkgs.nerd-fonts.hack
      pkgs.wl-clipboard
    ]
    ++ lib.optionals pkgs.stdenv.isDarwin [
      (pkgs.writeShellScriptBin "voxtype" ''exec /Applications/Voxtype.app/Contents/MacOS/voxtype-bin "$@"'')
    ];

    # Rex has no Homebrew cask and updates itself, and `rex server install`
    # does not cover macOS, so its CLI is used from inside the app's bundle.
    sessionPath = lib.optionals pkgs.stdenv.isDarwin [
      "${homeDirectory}/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS"
    ];
  };

  fonts.fontconfig.enable = pkgs.stdenv.isLinux;
  programs.home-manager.enable = true;

  programs.neovim = {
    enable = true;
    defaultEditor = true;
    viAlias = true;
    vimAlias = true;
    vimdiffAlias = true;
    withNodeJs = true;
    sideloadInitLua = true;
  };

  programs.starship = {
    enable = true;
    # Omarchy's own Bash initialization already starts Starship.
    enableBashIntegration = !pkgs.stdenv.isLinux;
  };

  # Starship only writes its init into a shell Home Manager manages, and macOS
  # has no other managed shell here.
  programs.zsh = lib.mkIf pkgs.stdenv.isDarwin {
    enable = true;
    # xdg.enable would otherwise put these under ~/.config/zsh. Keep the
    # conventional ~/.zshrc and ~/.zprofile instead.
    dotDir = homeDirectory;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    # Homebrew manages packages on this host, so keep it on PATH.
    profileExtra = ''
      eval "$(/opt/homebrew/bin/brew shellenv zsh)"
    '';
    # Machine-specific settings (work certificates, secrets, tool paths) stay
    # in untracked local files, so they are kept out of this repository.
    envExtra = ''
      [ -f "$HOME/.zshenv.local" ] && source "$HOME/.zshenv.local"
    '';
    initContent = ''
      bindkey '^f' autosuggest-accept
      [ -f "$HOME/.zshrc.local" ] && source "$HOME/.zshrc.local"
    '';
  };

  xdg.enable = true;
  # loaded by lazy.nvim as a local plugin, see config/nvim/lua/plugins/treesitter.lua
  xdg.dataFile."nvim/nix/nvim-treesitter".source = treesitterBundle;

  home.file = {
    ".config/nvim".source = config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/nvim";
    ".config/herdr/config.toml".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/herdr/config.toml";
    ".config/rex/init.lua".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/rex/init.lua";
    ".config/starship.toml".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/starship.toml";
    ".config/ghostty/config".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/ghostty/config";
    # Ghostty rejects an unknown key outright, so each host is given only the
    # keys its own build understands. Ghostty itself is a cask on macOS and
    # comes from Omarchy's own packages on Linux; neither is installed here.
    ".config/ghostty/platform.conf".source = config.lib.file.mkOutOfStoreSymlink (
      if pkgs.stdenv.isDarwin then
        "${dotfiles}/config/ghostty/macos.conf"
      else
        "${dotfiles}/config/ghostty/omarchy.conf"
    );
  }
  # Omarchy manages its own Voxtype config
  // lib.optionalAttrs pkgs.stdenv.isDarwin {
    ".config/voxtype/config.toml".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/voxtype/config.toml";
  }
  // agentSkillLinks;
}
