{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  home = config.home.homeDirectory;
  cfg = config.devFlow;
  devFlowPackage = inputs.dev-flow.packages.${pkgs.stdenv.hostPlatform.system}.default;

  linkSource =
    source: if lib.isDerivation source then source else config.lib.file.mkOutOfStoreSymlink source;

  json = {
    version = 1;
    root = lib.mapAttrsToList (_: root: {
      inherit (root) path state_root;
    }) cfg.root;
    repo = lib.mapAttrs (_: repo: {
      inherit (repo)
        layout
        default_branch
        seed
        prune
        hook
        hook_route
        ;
      link = lib.mapAttrs (_: toString) repo.link;
    }) cfg.repo;
  };

  dataFile = lib.concatMapAttrs (
    name: repo:
    lib.mapAttrs' (
      relative: source:
      lib.nameValuePair "dev-flow/worktree-link/${name}/${relative}" {
        source = linkSource source;
      }
    ) repo.link
  ) cfg.repo;
in
{
  config = lib.mkMerge [
    {
      xdg.configFile."dev-flow/repo-list.json".text = builtins.toJSON json;

      xdg.dataFile = dataFile;

      dp.devFlow = "${devFlowPackage}/bin/dev-flow";

      home.packages = [ devFlowPackage ];
    }

    # p roots and repos of the NixOS hosts; the work machine's list comes from cureety-home
    (lib.mkIf (!config.targets.genericLinux.enable) {
      devFlow = {
        root = {
          p = {
            path = "${home}/p";
            state_root = "${home}/p/llm-state";
          };
          dev.path = "${home}/dev";
        };

        repo = {
          nixconf.link."AGENTS.md" = "${home}/p/nixconf/main/AGENTS.md";
          llm-state.layout = "plain";
          llm-guide.layout = "plain";
          cli-core.link."AGENTS.md" = "${home}/p/cli-core/main/AGENTS.md";
          cureety-toolkit = { };
          learn.layout = "plain";
          listen = { };
          dev-flow.link."AGENTS.md" = "${home}/p/dev-flow/main/AGENTS.md";
        };
      };
    })
  ];
}
