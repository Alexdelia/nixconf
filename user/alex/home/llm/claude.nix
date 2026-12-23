{
  config,
  lib,
  pkgs,
  ...
}:
let
  home = config.home.homeDirectory;
  homeFromRoot = lib.removePrefix "/" home;
  llmGuide = "${home}/p/llm-guide";
  configDir = "${home}/.claude";
  cfg = config.programs.claude-code;
  devFlowPackage = config.devFlow.package;
  hooks = import ./dev-flow/claude.nix { inherit pkgs devFlowPackage; };
  statusLine = import ./status-line { inherit lib pkgs; };
  settings = {
    env = {
      ANTHROPIC_DEFAULT_OPUS_MODEL = "claude-opus-5-6";
      ANTHROPIC_DEFAULT_SONNET_MODEL = "claude-sonnet-5-6";
    };
    effortLevel = "high";
    modelSettings = {
      claude-fable-5-1.effortLevel = "xhigh";
      claude-fable-5-2.effortLevel = "xhigh";
      claude-opus-5.effortLevel = "high";
      claude-opus-5-5.effortLevel = "high";
      claude-opus-5-5.autoCompactWindow = "auto";
      claude-opus-5-6.effortLevel = "high";
      claude-opus-5-6.autoCompactWindow = "auto";
    };
    tui = "fullscreen";
    skipWorkflowUsageWarning = true;
    skipAutoPermissionPrompt = true;
    inherit hooks;
    statusLine = {
      type = "command";
      command = "${statusLine}/bin/claude-status-line";
      padding = 0;
    };
    permissions = {
      allow = [
        "Read(//${homeFromRoot}/p/llm-state/**)"
        "Edit(//${homeFromRoot}/p/llm-state/**)"
        "Read(//${homeFromRoot}/p/llm-guide/**)"
        "Edit(//${homeFromRoot}/p/llm-guide/**)"
      ];
      additionalDirectories = [
        "${home}/p/llm-state"
        "${home}/p/llm-guide"
      ];
    };
  };
  drift = import ./claude-drift {
    inherit pkgs settings;
    settingsPath = "${configDir}/settings.json";
  };
in
{
  assertions = [
    {
      assertion = cfg.package != null && lib.versionAtLeast cfg.package.version "2.1.277";
      message = "`claude-code` must be 2.1.277 or newer to read AGENTS.md";
    }
  ];

  programs.claude-code = {
    enable = true;
    package = pkgs.unstable.claude-code;
    mutableSettings = true;
    inherit configDir;

    plugins.claude-code-wakatime = import ./claude-wakatime-plugin.nix { inherit pkgs; };

    inherit settings;
  };

  customScript.claudeDrift = "${drift}/bin/claude-drift";

  home = {
    file = {
      "${configDir}/CLAUDE.md".source = config.lib.file.mkOutOfStoreSymlink "${llmGuide}/AGENTS.md";
      "${configDir}/agents".source = config.lib.file.mkOutOfStoreSymlink "${llmGuide}/agents";
      "${configDir}/skills/run-plan".source =
        config.lib.file.mkOutOfStoreSymlink "${llmGuide}/skills/run-plan";
      "${configDir}/skills/resume-plan".source =
        config.lib.file.mkOutOfStoreSymlink "${llmGuide}/skills/resume-plan";
      "${configDir}/skills/scan".source = config.lib.file.mkOutOfStoreSymlink "${llmGuide}/skills/scan";
      "${configDir}/skills/terse".source = config.lib.file.mkOutOfStoreSymlink "${llmGuide}/skills/terse";
      "${configDir}/rules".source = config.lib.file.mkOutOfStoreSymlink "${llmGuide}/rules";
    };

    activation = {
      claudeGuideCheck = lib.hm.dag.entryBefore [ "linkGeneration" ] ''
        missing=()
        for path in ${llmGuide}/AGENTS.md ${llmGuide}/agents ${llmGuide}/skills/run-plan ${llmGuide}/skills/resume-plan ${llmGuide}/skills/scan ${llmGuide}/skills/terse ${llmGuide}/rules; do
        	if [[ ! -e $path ]]; then
        		missing+=("$path")
        	fi
        done

        if (( ''${#missing[@]} > 0 )); then
        	printf 'claude-guide: missing %s\n' "''${missing[*]}" >&2
        	printf 'claude-guide: clone llm-guide or fix the checkout before switching\n' >&2
        	exit 1
        fi
      '';

      claudeDrift =
        lib.hm.dag.entryAfter
          (
            if cfg.mutableSettings && cfg.settings != { } then
              [ "claudeCodeSettings" ]
            else
              [ "linkGeneration" ]
          )
          ''
            ${drift}/bin/claude-drift
          '';
    };
  };
}
