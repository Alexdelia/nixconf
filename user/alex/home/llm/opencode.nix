{ pkgs, ... }:
let
  model = import ./opencode-model.nix;
in
{
  programs.opencode = {
    enable = true;
    package = pkgs.unstable.opencode;
    settings = {
      model = model.ref;
      update = "disable";
    };
    validateFiles.config = true;
  };
}
