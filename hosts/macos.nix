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
    # Homebrew refuses to load casks from a third-party tap it has not been
    # told to trust, and that refusal aborts activation.
    taps = [
      {
        name = "abue-ammar/tinycast";
        trusted = true;
      }
    ];
    brews = [ "herdr" ];
    casks = [
      "ghostty"
      "abue-ammar/tinycast/tinycast"
    ];
    onActivation = {
      autoUpdate = false;
      cleanup = "none";
      upgrade = false;
    };
  };

  users.users.${username}.home = "/Users/${username}";
  fonts.packages = [
    pkgs.nerd-fonts.hack
    pkgs.nerd-fonts.jetbrains-mono
  ];
}
