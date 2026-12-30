{ config, ... }:
let
  dataDir = "${config.xdg.dataHome}/mpd";
  listenDir = "${config.home.homeDirectory}/p/listen/main";
in
{
  imports = [
    ./client
    ./listenbrainz.nix
    ./mpdris2.nix
  ];

  services.mpd = {
    enable = config.hostOption.entertainment.music;

    musicDirectory = listenDir;
    playlistDirectory = "${listenDir}/output/playlist";

    inherit dataDir;
    dbFile = "${dataDir}/mpd.db";

    extraConfig = ''
      auto_update "yes"

      restore_paused "yes"

      replaygain "track"

      follow_inside_symlinks "yes"
      follow_outside_symlinks "yes"

      audio_output {
      	type "pipewire"
      	name "pipewire"
      }
    '';
  };
}
