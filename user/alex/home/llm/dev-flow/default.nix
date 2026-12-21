{
  config,
  inputs,
  lib,
  ...
}:
let
  home = config.home.homeDirectory;
in
{
  imports = [ inputs.dev-flow.homeModules.default ];

  config = lib.mkMerge [
    {
      dp.devFlow = "${config.devFlow.package}/bin/dev-flow";
    }

    (lib.mkIf (!config.targets.genericLinux.enable) {
      devFlow.root.dev.path = "${home}/dev";
    })

    {
      devFlow = {
        root.p = {
          path = "${home}/p";
          state_root = "${home}/p/llm-state";
          default = true;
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
    }
  ];
}
