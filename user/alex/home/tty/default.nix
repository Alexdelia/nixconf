{ config, ... }: {
  dp.term = config.terminal.command;

  imports = [
    ./colorterm.nix
    ./foot
    # ./alacritty
    # ./kitty
    # ./warp
  ];
}
