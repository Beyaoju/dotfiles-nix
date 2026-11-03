{
  pkgs,
  username,
  ...
}:
{
  nix.enable = false;
  nixpkgs.hostPlatform = "aarch64-darwin";
  security.pam.services.sudo_local.enable = false;

  nix-homebrew = {
    enable = true;
    user = username;
    autoMigrate = true;
  };

  system = {
    primaryUser = username;
    stateVersion = 6;
  };

  homebrew = {
    enable = true;
    brews = [ "herdr" ];
    casks = [ "ghostty" ];
    onActivation = {
      autoUpdate = false;
      cleanup = "none";
      upgrade = false;
    };
  };

  users.users.${username}.home = "/Users/${username}";
  fonts.packages = [
    pkgs.fira-code
    pkgs.maple-mono.truetype
    pkgs.nerd-fonts.hack
    pkgs.nerd-fonts.symbols-only
  ];
}
