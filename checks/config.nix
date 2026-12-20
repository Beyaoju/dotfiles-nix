# Rules about what the hosts install and link, checked on the evaluated
# configurations rather than on the text of the .nix files, so they hold
# however a module spells an option. A broken rule throws while
# `nix flake check --no-build` evaluates checks.x86_64-linux.config, so
# `dot check` reports it without building anything.
{ self, pkgs }:
let
  inherit (pkgs) lib;

  darwin = lib.mapAttrs (_user: system: system.config) self.darwinConfigurations;
  homes =
    lib.mapAttrs' (
      user: config: lib.nameValuePair "darwinConfigurations.${user}" config.home-manager.users.${user}
    ) darwin
    // {
      "homeConfigurations.omarchy" = self.homeConfigurations.omarchy.config;
    };

  linkedPaths =
    home: map (file: file.target) (lib.filter (file: file.enable) (lib.attrValues home.home.file));

  # Tools that write runtime state beside their config file.
  statefulConfigDirs = [
    ".config/herdr"
    ".config/rex"
  ];
  # Skills that their own tools install and update.
  toolManagedSkill = "\\.(agents|claude)/skills/(plannotator.*|visual-explainer|rex|twg.*)";

  darwinErrors =
    user: config:
    let
      inherit (config.homebrew) onActivation;
      # Every git variant (git, gitMinimal, gitFull) provides the git command.
      nixGit = lib.filter (package: package.meta.mainProgram or null == "git") (
        config.environment.systemPackages ++ config.home-manager.users.${user}.home.packages
      );
      gitReason = "macOS keeps Apple's system Git, which honors system-managed certificate authorities.";
    in
    lib.optional (onActivation.autoUpdate || onActivation.upgrade || onActivation.cleanup != "none") (
      "darwinConfigurations.${user} sets homebrew.onActivation.autoUpdate = "
      + "${lib.boolToString onActivation.autoUpdate}, upgrade = ${lib.boolToString onActivation.upgrade}, "
      + "and cleanup = \"${onActivation.cleanup}\". With any of them on, every dot apply updates or "
      + "removes Homebrew formulae this repository does not name. Set autoUpdate = false, "
      + "upgrade = false, and cleanup = \"none\" in hosts/macos.nix."
    )
    ++ lib.optional (nixGit != [ ]) (
      "darwinConfigurations.${user} installs git from Nix (${toString nixGit}). ${gitReason} "
      + "Keep pkgs.git in the Linux-only list in modules/home.nix, and do not enable an option "
      + "that installs it on macOS, such as programs.git.enable."
    )
    ++ lib.optional (lib.any (brew: brew.name == "git") config.homebrew.brews) (
      "darwinConfigurations.${user} installs git from Homebrew. ${gitReason} "
      + "Remove \"git\" from homebrew.brews in hosts/macos.nix."
    );

  homeErrors =
    host: home:
    let
      paths = linkedPaths home;
    in
    map (
      dir:
      "${host} links the whole ${dir} directory. The tool writes runtime state there, which "
      + "would land in this repository. Link each authored file on its own, as "
      + "\"${dir}/<file>\".source = mkOutOfStoreSymlink \"\${dotfiles}/config/${lib.removePrefix ".config/" dir}/<file>\"."
    ) (lib.filter (dir: lib.elem dir paths || lib.elem "${dir}/" paths) statefulConfigDirs)
    ++ map (
      path:
      "${host} links ${path}, a skill that its own tool installs and updates. A copy in "
      + "agents/skills would shadow that version on every host. Delete the directory from "
      + "agents/skills and leave the skill local and untracked."
    ) (lib.filter (path: builtins.match toolManagedSkill path != null) paths);

  errors =
    lib.concatLists (lib.mapAttrsToList darwinErrors darwin)
    ++ lib.concatLists (lib.mapAttrsToList homeErrors homes);
in
if errors == [ ] then
  pkgs.runCommand "check-config" { } "touch $out"
else
  throw ("\n" + lib.concatStringsSep "\n\n" errors)
