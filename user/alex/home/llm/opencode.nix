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
      plugins = [ "@wakatime/opencode-wakatime" ];
      update = "disable";
      compaction = {
        buffer = "70%";
        keep.tokens = 30000;
      };
    };
    validateFiles.config = true;
  };
}
