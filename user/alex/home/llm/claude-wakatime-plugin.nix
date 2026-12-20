{ pkgs }:
let
  syncHook = [
    {
      matcher = "";
      hooks = [
        {
          type = "command";
          command = "\${CLAUDE_PLUGIN_ROOT}/scripts/run";
          async = true;
        }
      ];
    }
  ];
  hookFile = pkgs.writeText "hooks.json" (
    builtins.toJSON {
      hooks = {
        PostToolUse = syncHook;
        SessionEnd = syncHook;
      };
    }
  );
in
pkgs.applyPatches {
  name = "claude-code-wakatime";
  src = pkgs.fetchFromGitHub {
    owner = "wakatime";
    repo = "claude-code-wakatime";
    rev = "v4.1.2";
    hash = "sha256-3vm7c9J2qfMhLHT9ptqcG25D6qu0wrhA164Un8N1rbM=";
  };
  postPatch = ''
    cp ${hookFile} hooks/hooks.json
  '';
}
