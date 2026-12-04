{ pkgs, ... }:
{
  home.packages = [ pkgs.openssh_gssapi ];
}
