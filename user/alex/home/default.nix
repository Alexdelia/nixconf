{ ... }: {
  imports = [
    ../../../common/option
    ../../../common/option/host-option/home-manager-module.nix

    ./session-variable.nix
    ./fs
    ./pkg
    ./font
    ./keyboard
    ./shell
    ./script
    ./llm
    ./ssh
    ./tty
    ./music
    ./calculator
    ./editor
    ./browser
    ./de
    ./sops
    ./system-monitor
  ];
}
