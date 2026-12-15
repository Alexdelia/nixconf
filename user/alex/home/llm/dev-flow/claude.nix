{
  pkgs,
  devFlowPackage,
}:
let
  worktreeCreate = pkgs.writeShellApplication {
    name = "dev-flow-worktree-create";
    runtimeInputs = [ devFlowPackage ];
    text = ''
      exec dev-flow worktree add --hook
    '';
  };

  worktreeRemove = pkgs.writeShellApplication {
    name = "dev-flow-worktree-remove";
    runtimeInputs = [ devFlowPackage ];
    text = ''
      exec dev-flow worktree delete --hook
    '';
  };

  worktreeGuard = pkgs.writeShellApplication {
    name = "dev-flow-worktree-guard";
    runtimeInputs = [ devFlowPackage ];
    text = ''
      exec dev-flow worktree guard
    '';
  };
in
{
  WorktreeCreate = [
    {
      hooks = [
        {
          type = "command";
          command = "${worktreeCreate}/bin/dev-flow-worktree-create";
          timeout = 1800;
        }
      ];
    }
  ];

  WorktreeRemove = [
    {
      hooks = [
        {
          type = "command";
          command = "${worktreeRemove}/bin/dev-flow-worktree-remove";
        }
      ];
    }
  ];

  PreToolUse = [
    {
      matcher = "Bash";
      hooks = [
        {
          type = "command";
          command = "${worktreeGuard}/bin/dev-flow-worktree-guard";
        }
      ];
    }
  ];
}
