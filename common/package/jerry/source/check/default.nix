{ pkgs }:
let
  jerrySource = import ../. {
    inherit pkgs;
    curl = import ../../test-support/fake-curl.nix { inherit pkgs; };
    uncheckedLimit = 1000;
    checkedLimit = 3000;
  };
in
pkgs.runCommand "jerry-source-check"
  {
    nativeBuildInputs = [
      jerrySource
      pkgs.openssl
      pkgs.procps
      pkgs.ripgrep
      pkgs.util-linux
    ];
  }
  ''
    ${import ../../test-support/scene.nix}
    ${import ../../test-support/hd1-scene.nix { inherit (pkgs) lib; }}
    ${import ./request.nix}
    ${import ./zokoanime.nix { inherit pkgs; }}
    ${import ./comparison.nix}
    ${import ./hd1.nix}
    ${import ./choice.nix}
    touch $out
  ''
