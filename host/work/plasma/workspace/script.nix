{
  config,
  pkgs,
  lib,
}:
let
  role = import ../../../../user/alex/home/de/sway/role.nix;

  roleIndex =
    name:
    let
      find =
        index: names: if builtins.head names == name then index else find (index + 1) (builtins.tail names);
    in
    find 1 role.list;

  ttyIndex = roleIndex "tty";
  tuiIndex = roleIndex "tui";
  qdbus = "${pkgs.kdePackages.qttools}/bin/qdbus";
  prelude = import ./prelude.nix {
    inherit
      config
      pkgs
      ttyIndex
      tuiIndex
      ;
  };

  mkScript =
    name: body:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs =
        with pkgs;
        [
          uutils-coreutils-noprefix
          ripgrep
          foot
        ]
        ++ [ config.programs.claude-code.package ];
      text = prelude + body;
    };

  kwinScriptService =
    {
      name,
      script,
      description,
    }:
    let
      load = mkScript "plasma-${name}-load" /* bash */ ''
        ${qdbus} org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript ${name} >/dev/null 2>&1 || true
        ${qdbus} org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript ${script} ${name} >/dev/null
        ${qdbus} org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null
      '';
    in
    {
      Unit = {
        Description = description;
        PartOf = [ "graphical-session.target" ];
        After = [
          "graphical-session.target"
          "plasma-kwin_wayland.service"
        ];
      };

      Service = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = lib.getExe load;
      };

      Install.WantedBy = [ "graphical-session.target" ];
    };

  shifted = [
    "!"
    "@"
    "#"
    "$"
    "%"
    "^"
    "&"
    "*"
    "("
    ")"
  ];

  desktops = role.list |> builtins.length |> lib.range 1;

  launcher = script: {
    inherit (script) name;
    exec = lib.getExe script;
    noDisplay = true;
    startupNotify = false;
    type = "Application";
  };
in
{
  inherit
    role
    ttyIndex
    tuiIndex
    qdbus
    mkScript
    kwinScriptService
    shifted
    desktops
    launcher
    ;
}
