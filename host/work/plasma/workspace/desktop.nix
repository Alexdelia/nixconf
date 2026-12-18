{
  config,
  pkgs,
  lib,
  ...
}:
let
  script = import ./script.nix { inherit config pkgs lib; };
  inherit (script)
    desktops
    launcher
    mkScript
    role
    shifted
    tuiIndex
    ;

  wsMove = mkScript "plasma-ws-move" /* bash */ ''
    kwin_js ws-move "
    	const d = workspace.desktops[$1 - 1];
    	const w = workspace.activeWindow;
    	if (d) {
    		if (w) {
    			w.desktops = [d];
    		}
    		workspace.currentDesktop = d;
    	}
    "
  '';

  devFlowDesktop = mkScript "dev-flow-desktop" /* bash */ ''
    command="$1"
    shift
    case "$command" in
    	current)
    		id="$(am CurrentActivity)"
    		am ActivityName "$id"
    		;;
    	rename)
    		old="$1"
    		new="$2"
    		if ! id="$(activity_id_by_name "$old")"; then
    			printf 'no such activity: %s\n' "$old" >&2
    			exit 1
    		fi
    		am SetActivityName "$id" "$new"
    		;;
    	activate)
    		if ! id="$(activity_id_by_name "$1")"; then
    			printf 'no such activity: %s\n' "$1" >&2
    			exit 1
    		fi
    		want="$(desktop)"
    		am SetCurrentActivity "$id" >/dev/null
    		keep_desktop "$want"
    		;;
    	open)
    		name="$1"
    		dir="$2"
    		shift 2
    		if [ "$1" = "--" ]; then shift; fi
    		command -v foot >/dev/null || { printf 'foot: not found\n' >&2; exit 1; }
    		command -v claude >/dev/null || { printf 'claude: not found\n' >&2; exit 1; }
    		[ -d "$dir" ] || { printf 'directory not found: %s\n' "$dir" >&2; exit 1; }
    		id="$(activity_named "$name")"
    		want="$(desktop)"
    		am SetCurrentActivity "$id" >/dev/null
    		keep_desktop "$want"
    		suffix="$$-$(date +%s)"
    		tty_app="dev-flow-tty-$suffix"
    		tui_app="dev-flow-tui-$suffix"
    		kwin_open_watch "dev-flow-open-$suffix" "$id" "$tty_app" "$tui_app"
    		foot --app-id="$tty_app" --working-directory="$dir" >/dev/null 2>&1 &
    		foot --app-id="$tui_app" --working-directory="$dir" claude "$@" >/dev/null 2>&1 &
    		kwin_js focus-tui "
    			const d = workspace.desktops[${toString (tuiIndex - 1)}];
    			if (d) {
    				workspace.currentDesktop = d;
    			}
    		"
    		;;
    	*)
    		printf 'unknown desktop command: %s\n' "$command" >&2
    		exit 64
    		;;
    esac
  '';
in
{
  home.packages = [
    wsMove
    devFlowDesktop
  ];

  xdg.desktopEntries = {
    "net.local.view" = {
      name = "dev-flow view";
      exec = "${config.dp.term} -e ${config.dp.devFlow} view --pick";
      noDisplay = true;
      startupNotify = false;
      type = "Application";
    };

    "net.local.ws-move" = (launcher wsMove) // {
      actions =
        desktops
        |> map (i: {
          name = toString i;
          value = {
            name = "move window to ${builtins.elemAt role.list (i - 1)}";
            exec = "${lib.getExe wsMove} ${toString i}";
          };
        })
        |> lib.listToAttrs;
    };
  };

  programs.plasma.shortcuts = {
    "services/net.local.ws-move.desktop" =
      desktops
      |> map (i: {
        name = toString i;
        value = "Meta+${builtins.elemAt shifted (i - 1)}";
      })
      |> lib.listToAttrs;

    plasmashell."switch to next activity" = "none";

    kwin = {
      "Walk Through Windows" = "Alt+Tab";
      "Walk Through Windows (Reverse)" = "Alt+Shift+Tab";
      "Walk Through Windows of Current Application" = "Alt+`";
      "Walk Through Windows of Current Application (Reverse)" = "Alt+~";
    };
  };
}
