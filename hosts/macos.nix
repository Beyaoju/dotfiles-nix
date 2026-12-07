{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  # nix-homebrew stamps its version and ships a launcher for the Homebrew
  # release in its own flake.lock. The Homebrew code comes from brew-src in
  # flake.nix, which follows Git transport. Both must be the same release, or
  # brew fails at startup.
  brewSrcRef = (lib.importJSON ../flake.lock).nodes.brew-src.original.ref;
  nixHomebrewRef = "refs/tags/${config.nix-homebrew.package.version}";
  asUser = ''launchctl asuser "$(id -u -- ${username})" sudo --user=${username} --'';

  # Tinycast stores each shortcut as a JSON string, in Carbon's modifier masks
  # and virtual key codes
  shortcut =
    carbonModifiers: carbonKeyCode:
    builtins.toJSON {
      combo._0 = { inherit carbonModifiers carbonKeyCode; };
    };
  cmd = 256;
  ctrlShift = 4608;
  # Tinycast's Hyper key with Shift included: control, option, shift and command
  hyper = 6912;

  appShortcuts = {
    "com.apple.Notes" = shortcut hyper 45; # N
    "com.google.Chrome" = shortcut hyper 11; # B
    "com.microsoft.Outlook" = shortcut hyper 31; # O
    "com.microsoft.teams2" = shortcut hyper 4; # H
    "com.mitchellh.ghostty" = shortcut hyper 49; # space
    "com.postmanlabs.mac" = shortcut hyper 35; # P
    "com.spotify.client" = shortcut hyper 46; # M
    "com.tinyspeck.slackmacgap" = shortcut hyper 1; # S
  };
in
{
  assertions = [
    {
      assertion = brewSrcRef == nixHomebrewRef;
      message = "brew-src in flake.nix is ${brewSrcRef}, but nix-homebrew expects ${nixHomebrewRef}. Set brew-src to ${nixHomebrewRef} and run `nix flake update brew-src`.";
    }
  ];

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

    defaults.universalaccess = {
      reduceMotion = true;
      reduceTransparency = true;
    };
    defaults.dock = {
      launchanim = false;
      mineffect = "scale";
    };

    defaults.CustomUserPreferences."com.tinycast.app" = {
      "hotkey.togglePalette" = shortcut cmd 49; # space

      windowManagementEnabled = true;
      "hotkey.windowCommand.left-half" = shortcut ctrlShift 123; # left
      "hotkey.windowCommand.right-half" = shortcut ctrlShift 124; # right
      "hotkey.windowCommand.top-half" = shortcut ctrlShift 126; # up
      "hotkey.windowCommand.bottom-half" = shortcut ctrlShift 125; # down
      "hotkey.windowCommand.top-left-quarter" = shortcut ctrlShift 32; # U
      "hotkey.windowCommand.top-right-quarter" = shortcut ctrlShift 34; # I
      "hotkey.windowCommand.bottom-left-quarter" = shortcut ctrlShift 38; # J
      "hotkey.windowCommand.bottom-right-quarter" = shortcut ctrlShift 40; # K
      "hotkey.windowCommand.maximize" = shortcut ctrlShift 3; # F

      hyperKeyPhysicalKey = "capsLock";
      hyperKeyQuickPress = "escape";

      # Tinycast only loads shortcuts for the apps listed here
      boundAppBundleIDs = lib.attrNames appShortcuts;
    }
    // lib.mapAttrs' (id: lib.nameValuePair "hotkey.app.${id}") appShortcuts;

    # Frees Cmd+Space for Tinycast. Setting AppleSymbolicHotKeys through
    # system.defaults would replace every system shortcut, so only Spotlight's
    # entry (64) is rewritten, then applied without logging out.
    activationScripts.postActivation.text = ''
      ${asUser} defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 64 \
        '<dict><key>enabled</key><false/><key>value</key><dict><key>parameters</key><array><integer>32</integer><integer>49</integer><integer>1048576</integer></array><key>type</key><string>standard</string></dict></dict>'
      ${asUser} /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u
    '';
  };

  homebrew = {
    enable = true;
    brews = [ "herdr" ];
    casks = [
      "ghostty"
      "tinycast"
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
