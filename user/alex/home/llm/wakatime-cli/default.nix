{ config, pkgs, ... }:
let
  wakatimeCli = "${import ./package.nix { inherit pkgs; }}/bin/wakatime-cli";
  pluginCliDirectory =
    if config.targets.genericLinux.enable then
      "${config.home.homeDirectory}/.wakatime"
    else
      "${config.xdg.configHome}/wakatime/.wakatime";
  pluginCli = {
    source = wakatimeCli;
    force = true;
  };
in
{
  home.file = {
    "${pluginCliDirectory}/wakatime-cli-linux-amd64" = pluginCli;
    "${pluginCliDirectory}/wakatime-cli" = pluginCli;
  };
}
