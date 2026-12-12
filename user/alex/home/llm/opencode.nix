{ pkgs, ... }:
{
  programs.opencode = {
    enable = true;
    package = pkgs.unstable.opencode;
    settings = {
      model = "opencode/deepseek-v4.1-flash-free";
      update = "disable";
    };
    validateFiles.config = true;
  };
}
