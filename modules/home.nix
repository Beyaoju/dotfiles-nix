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

  xdg.enable = true;

  home.file = {
    ".config/nvim".source = config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/nvim";
    ".config/herdr/config.toml".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/herdr/config.toml";
  };
}
