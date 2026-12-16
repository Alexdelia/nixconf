{
  description = "Alexdelia's nix/nixos config";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    pre-commit-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    crane.url = "github:ipetkov/crane";

    dev-flow.url = "github:Alexdelia/dev-flow/9debe0b2eca757ac967143b6a92aa075e70dbc6b";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    base16.url = "github:SenchoPens/base16.nix";
    vity-base24 = {
      url = "github:Alexdelia/vity-base24";
      flake = false;
    };
    vity-nvim = {
      url = "github:Alexdelia/vity.nvim";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.rust-overlay.inputs.nixpkgs.follows = "nixpkgs";
    };
    stylix = {
      url = "github:nix-community/stylix/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.base16.follows = "base16";
    };
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    # not yet in nixpkgs (https://github.com/NixOS/nixpkgs/pull/306159)
    swhkd = {
      url = "github:waycrate/swhkd";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    jerry = {
      url = "github:justchokingaround/jerry";
      flake = false;
    };

    # eww = {
    #   url = "github:elkowar/eww";
    #   # inputs.nixpkgs.follows = "nixpkgs";
    # };
  };

  outputs =
    inputs:
    let
      hosts = {
        jiruo = {
          system = "x86_64-linux";
          stateVersion = "24.05";
          isNixos = true;
          users = [ "alex" ];
        };
        marulk = {
          system = "x86_64-linux";
          stateVersion = "24.05";
          isNixos = true;
          users = [ "alex" ];
        };
        riko = {
          system = "x86_64-linux";
          stateVersion = "24.05";
          isNixos = true;
          users = [ "alex" ];
        };
        work = {
          system = "x86_64-linux";
          stateVersion = "24.05";
          isNixos = false;
          users = [ "alexandre" ];
        };
      };
    in
    (import ./host {
      inherit inputs;
      inherit hosts;
    })
    // (import ./hooks.nix {
      inherit inputs;
      inherit hosts;
    })
    // {
      packages.x86_64-linux =
        let
          pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;
        in
        {
          run-metrics = import ./user/alex/home/llm/run-metrics {
            inherit pkgs;
            opencode = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.opencode;
          };
          agent-commit = import ./user/alex/home/llm/agent-commit { inherit pkgs; };
          llm-state-status = import ./user/alex/home/llm/llm-state-status { inherit pkgs; };
        };
    };
}
