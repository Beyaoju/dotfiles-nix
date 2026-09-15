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
in
{
  home = {
    inherit homeDirectory username;
    stateVersion = "26.05";

    packages = [
      inputs.home-manager.packages.${system}.home-manager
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
      pkgs.unzip
    ]
    ++ lib.optionals pkgs.stdenv.isLinux [
      inputs.herdr.packages.${system}.default
      pkgs.git
      pkgs.nerd-fonts.hack
      pkgs.wl-clipboard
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
    initContent = ''
      bindkey '^f' autosuggest-accept
    '';
  };

  xdg.enable = true;

  home.file = {
    ".config/nvim".source = config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/nvim";
    ".config/herdr/config.toml".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/herdr/config.toml";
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
  };
}
