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

  sessionHook =
    suffix: event:
    pkgs.writeShellApplication {
      name = "dev-flow-session-${suffix}";
      runtimeInputs = [ devFlowPackage ];
      text = ''
        exec dev-flow session hook ${event}
      '';
    };

  sessionStart = sessionHook "start" "session-start";
  sessionPrompt = sessionHook "prompt" "user-prompt-submit";
  sessionStop = sessionHook "stop" "stop";
  sessionNotification = sessionHook "notification" "notification";
  sessionEnd = sessionHook "end" "session-end";
  sessionCwdChanged = sessionHook "cwd-changed" "cwd-changed";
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

  SessionStart = [
    {
      hooks = [
        {
          type = "command";
          command = "${sessionStart}/bin/dev-flow-session-start";
        }
      ];
    }
  ];

  UserPromptSubmit = [
    {
      hooks = [
        {
          type = "command";
          command = "${sessionPrompt}/bin/dev-flow-session-prompt";
        }
      ];
    }
  ];

  Stop = [
    {
      hooks = [
        {
          type = "command";
          command = "${sessionStop}/bin/dev-flow-session-stop";
        }
      ];
    }
  ];

  Notification = [
    {
      hooks = [
        {
          type = "command";
          command = "${sessionNotification}/bin/dev-flow-session-notification";
        }
      ];
    }
  ];

  SessionEnd = [
    {
      hooks = [
        {
          type = "command";
          command = "${sessionEnd}/bin/dev-flow-session-end";
        }
      ];
    }
  ];

  CwdChanged = [
    {
      hooks = [
        {
          type = "command";
          command = "${sessionCwdChanged}/bin/dev-flow-session-cwd-changed";
        }
      ];
    }
  ];
}
