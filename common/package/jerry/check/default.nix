{ inputs, system }:
let
  pkgs = inputs.nixpkgs-unstable.legacyPackages.${system};

  jerry = import ../. {
    inherit inputs;
    final.unstable = pkgs;
  };
  fakeCurl = import ../test-support/fake-curl.nix { inherit pkgs; };
  jerrySource = import ../source {
    inherit pkgs;
    curl = fakeCurl;
    uncheckedLimit = 1000;
    checkedLimit = 3000;
  };
in
pkgs.runCommand "jerry-check"
  {
    nativeBuildInputs = [
      fakeCurl
      jerrySource
      pkgs.jq
      pkgs.openssl
      pkgs.procps
      pkgs.ripgrep
      pkgs.util-linux
    ]
    ++ import ../test-support/fake-desktop.nix { inherit pkgs; };
  }
  ''
    ${import ../test-support/scene.nix}
    ${import ../test-support/hd1-scene.nix { inherit (pkgs) lib; }}
    ${import ../test-support/jerry-scene.nix { inherit jerry; }}
    ${import ./playback.nix}
    ${import ./early-start.nix}
    touch $out
  ''
