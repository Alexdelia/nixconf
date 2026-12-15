{ lib, ... }:
let
  inherit (lib) mkOption types;
in
{
  options.devFlow = {
    root = mkOption {
      description = "repo roots the dev-flow repo list knows, key is a slug (p, dev); a null `state_root` disables branch folders there";

      type = types.attrsOf (
        types.submodule {
          options = {
            path = mkOption {
              description = "root directory holding the repos, absolute";

              type = types.str;
            };
            state_root = mkOption {
              description = "llm-state checkout holding `repo/<repo>/branch/<branch>`";

              type = types.nullOr types.str;

              default = null;
            };
          };
        }
      );

      default = { };
    };

    repo = mkOption {
      description = "repos in the dev-flow repo list, key is the repo folder basename";

      type = types.attrsOf (
        types.submodule {
          options = {
            layout = mkOption {
              description = "bare: git dir + worktrees, worktree commands allowed; plain: ordinary clone, worktree commands refused";

              type = types.enum [
                "bare"
                "plain"
              ];

              default = "bare";
            };
            default_branch = mkOption {
              description = "branch new worktrees start from and delete refuses";

              type = types.str;

              default = "main";
            };
            link = mkOption {
              description = "files symlinked into every worktree, key is the worktree-relative path, value the source file or a checked derivation of it";

              type = types.attrsOf (types.either types.path types.package);

              default = { };
            };
            seed = mkOption {
              description = "ignored entries copied from the source worktree into a new one";

              type = types.listOf types.str;

              default = [ "target" ];
            };
            prune = mkOption {
              description = "entries never copied into a new worktree, matched by name (glob) or by path prefix and again inside every copied tree";

              type = types.listOf types.str;

              default = [ ];
            };
            hook = mkOption {
              description = "session hooks may create and delete this repo's worktrees; false keeps creation with the repo's own tool";

              type = types.bool;

              default = true;
            };
            hook_route = mkOption {
              description = "command a session should use when `hook` is false";

              type = types.nullOr types.str;

              default = null;
            };
          };
        }
      );

      default = { };
    };
  };
}
