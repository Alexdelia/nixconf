{ pkgs }:
let
  jerrySource = import ../. {
    inherit pkgs;
    curl = import ../../test-support/fake-curl.nix { inherit pkgs; };
  };
in
pkgs.runCommand "jerry-source-check"
  {
    nativeBuildInputs = [
      jerrySource
      pkgs.openssl
      pkgs.ripgrep
    ];
  }
  ''
    ${import ../../test-support/scene.nix}
    ${import ./zokoanime.nix { inherit pkgs; }}
    ${import ./comparison.nix}
    ${import ./hd1.nix { inherit (pkgs) lib; }}
    touch $out
  ''
