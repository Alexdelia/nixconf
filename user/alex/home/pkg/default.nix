{
  lib,
  pkgs,
  config,
  ...
}:
let
  clipboard = if config.hostOption.spec.wlroots then pkgs.wl-clipboard-rs else pkgs.wl-clipboard;
in
{
  dp = {
    clipboard-copy = "${clipboard}/bin/wl-copy";
    clipboard-paste = "${clipboard}/bin/wl-paste";
  };

  imports = [
    ./mime.nix

    ## shell essentials
    ./git
    ./bat.nix
    ./eza.nix
    ./zoxide.nix
    ./direnv.nix

    ## keyboard remapping
    # ./kanata
  ];

  home.packages =
    with pkgs;
    [
      ## shell essentials
      ### rust
      ripgrep
      xcp
      fd
      sd
      bfs
      dysk
      typos
      tlrc
      numbat
      ouch
      oxker
      skim
      jaq
      ### rest
      clipboard # if wlroots, use wl-clipboard-rs, else wl-clipboard
      wget # `ruget` is slower and less maintained

      ## nix
      nh
      nix-output-monitor
      nixfmt
    ]
    ++ (
      if config.hostOption.type == "full" then
        [
          onlyoffice-desktopeditors
        ]
      else
        [ ]
    )
    ++ (
      if config.hostOption.work then
        with pkgs.unstable;
        [
          ruff
          ty
        ]
      else
        [ ]
    )
    ++ (
      if
        (
          config.hostOption.type == "full"
          && pkgs.stdenv.hostPlatform.system != "aarch64-linux"
          && !config.targets.genericLinux.enable
        )
      then
        [
          slack
        ]
      else
        [ ]
    );

  nixpkgs.config = lib.mkIf config.targets.genericLinux.enable {
    allowUnfreePredicate =
      pkg:
      builtins.elem (lib.getName pkg) [
        "claude-code"
        "copilot.vim"
        "slack"
      ];
  };
}
