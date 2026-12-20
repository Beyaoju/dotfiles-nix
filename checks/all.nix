# Each checks/*.py script becomes checks.x86_64-linux.<name>.
# `dot check` runs the same scripts directly, because `nix flake check
# --no-build` only evaluates these derivations. checks.x86_64-linux.config
# holds the rules about the evaluated hosts, which evaluation alone checks.
{ self, nixpkgs }:
let
  lib = nixpkgs.lib;
  pkgs = nixpkgs.legacyPackages.x86_64-linux;
  scripts = lib.filter (name: lib.hasSuffix ".py" name) (lib.attrNames (builtins.readDir ./.));
  check =
    name:
    let
      script = ./. + "/${name}";
    in
    pkgs.runCommand "check-${lib.removeSuffix ".py" name}"
      {
        nativeBuildInputs = [ pkgs.python3 ];
      }
      ''
        python3 ${script} ${self}
        touch "$out"
      '';
in
{
  x86_64-linux =
    lib.listToAttrs (
      map (name: {
        name = lib.removeSuffix ".py" name;
        value = check name;
      }) scripts
    )
    // {
      config = import ./config.nix { inherit self pkgs; };
    };
}
