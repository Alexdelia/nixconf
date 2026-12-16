{
  config,
  pkgs,
  lib,
  ...
}:
let
  role = import ../../../user/alex/home/de/sway/role.nix;

  roleIndex =
    name:
    let
      find =
        index: names: if builtins.head names == name then index else find (index + 1) (builtins.tail names);
    in
    find 1 role.list;

  ttyIndex = roleIndex "tty";
  tuiIndex = roleIndex "tui";

  qdbus = "${pkgs.kdePackages.qttools}/bin/qdbus";

  wallpaper = toString config.programs.plasma.workspace.wallpaper;

  globalizeScript = pkgs.writeText "plasma-globalize.js" ''
    const globalFrom = ${toString role.globalFrom};
    const promoted = new Set();

    function isGlobal(w) {
    	return w.desktops.some(d => d.x11DesktopNumber >= globalFrom);
    }

    function apply(w) {
    	if (!w.normalWindow) {
    		return;
    	}

    	if (isGlobal(w)) {
    		if (w.activities.length !== 0) {
    			promoted.add(w.internalId);
    			w.activities = [];
    		}
    	} else if (promoted.has(w.internalId)) {
    		promoted.delete(w.internalId);
    		w.activities = [workspace.currentActivity];
    	}
    }

    function track(w) {
    	apply(w);
    	w.desktopsChanged.connect(() => apply(w));
    }

    workspace.windowList().forEach(track);
    workspace.windowAdded.connect(track);
  '';

  reapScript = pkgs.writeText "plasma-activity-reap.js" ''
    const globalFrom = ${toString role.globalFrom};

    function isLocalTo(w, activity) {
    	return w.normalWindow
    		&& w.activities.includes(activity)
    		&& !w.desktops.some(d => d.x11DesktopNumber >= globalFrom);
    }

    workspace.windowRemoved.connect(() => {
    	const activity = workspace.currentActivity;
    	if (workspace.windowList().some(w => isLocalTo(w, activity))) {
    		return;
    	}

    	callDBus(
    		"org.freedesktop.systemd1",
    		"/org/freedesktop/systemd1",
    		"org.freedesktop.systemd1.Manager",
    		"StartUnit",
    		"plasma-activity-reap@" + activity + ".service",
    		"replace"
    	);
    });
  '';

  prelude = ''
    am() {
    	local method="$1"
    	shift
    	${qdbus} org.kde.ActivityManager /ActivityManager/Activities "org.kde.ActivityManager.Activities.$method" "$@"
    }

    desktop() {
    	${qdbus} org.kde.KWin /VirtualDesktopManager org.kde.KWin.VirtualDesktopManager.current "$@"
    }

    keep_desktop() {
    	local want="$1"
    	for _ in 1 2 3 4 5 6 7 8; do
    		if [ "$(desktop)" = "$want" ]; then return 0; fi
    		desktop "$want" >/dev/null
    		sleep 0.03
    	done
    }

    kwin_js() {
    	local name="$1" js="$2" file
    	file="$(mktemp --suffix=.js)"
    	printf '%s\n' "$js" >"$file"
    	${qdbus} org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "$name" >/dev/null 2>&1 || true
    	${qdbus} org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$file" "$name" >/dev/null
    	${qdbus} org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null
    	${qdbus} org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "$name" >/dev/null 2>&1 || true
    	rm -f "$file"
    }

    keep_wallpaper() {
    	${qdbus} org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "
    		const group = ['Wallpaper', 'org.kde.image', 'General'];

    		const image = desktops().reduce((found, d) => {
    			d.currentConfigGroup = group;
    			return found || d.readConfig('Image');
    		}, null) || '${wallpaper}';

    		desktops().forEach(d => {
    			d.currentConfigGroup = group;
    			if (!d.readConfig('Image')) {
    				d.wallpaperPlugin = 'org.kde.image';
    				d.writeConfig('Image', image);
    			}
    		});
    	" >/dev/null
    }

    state_dir="''${XDG_STATE_HOME:-$HOME/.local/state}/dev-flow"
    base_state="$state_dir/plasma-base-activity"

    new_activity() {
    	am AddActivity "''${1:-branch-$(date +%H%M%S)}"
    }

    activity_id_exists() {
    	local want="$1" id
    	while IFS= read -r id; do
    		if [ "$id" = "$want" ]; then return 0; fi
    	done < <(am ListActivities)
    	return 1
    }

    activity_id_by_name() {
    	local want="$1" id
    	while IFS= read -r id; do
    		if [ "$(am ActivityName "$id")" = "$want" ]; then
    			printf '%s' "$id"
    			return 0
    		fi
    	done < <(am ListActivities)
    	return 1
    }

    activity_named() {
    	local name="$1" id
    	if id="$(activity_id_by_name "$name")"; then
    		printf '%s' "$id"
    	else
    		new_activity "$name"
    	fi
    }

    base_activity() {
    	local id name fallback=""
    	local -a acts=()
    	if [ -s "$base_state" ]; then
    		id="$(<"$base_state")"
    		if activity_id_exists "$id"; then
    			printf '%s' "$id"
    			return 0
    		fi
    	fi
    	mapfile -t acts < <(am ListActivities)
    	for id in "''${acts[@]}"; do
    		name="$(am ActivityName "$id")"
    		case "$name" in
    			default|Default)
    				mkdir -p "$state_dir"
    				printf '%s\n' "$id" >"$base_state"
    				printf '%s' "$id"
    				return 0
    				;;
    			branch-*|*/*) ;;
    			*)
    				if [ -z "$fallback" ]; then fallback="$id"; fi
    				;;
    		esac
    	done
    	if [ -n "$fallback" ]; then
    		id="$fallback"
    	else
    		id="$(new_activity default)"
    	fi
    	mkdir -p "$state_dir"
    	printf '%s\n' "$id" >"$base_state"
    	printf '%s' "$id"
    }

    kwin_open_watch() {
    	local name="$1" activity_id="$2" tty_app="$3" tui_app="$4" file
    	file="$(mktemp --suffix=.js)"
    	printf '%s\n' \
    		'const targets = {' >"$file"
    	printf '\t"%s": { desktop: %s },\n' "$tty_app" ${toString ttyIndex} >>"$file"
    	printf '\t"%s": { desktop: %s }\n' "$tui_app" ${toString tuiIndex} >>"$file"
    	printf '%s\n' \
    		'};' \
    		'let remaining = 2;' \
    		'function apply(window) {' \
    		'	if (!window) {' \
    		'		return;' \
    		'	}' \
    		'	const keys = [ window.resourceClass, window.resourceName ];' \
    		'	for (const key of keys) {' \
    		'		if (key && targets[key]) {' \
    		'			const target = targets[key];' \
    		'			const desktop = workspace.desktops[target.desktop - 1];' \
    		'			if (desktop) {' \
    		'				window.desktops = [ desktop ];' \
    		'			}' >>"$file"
    	printf '\t\t\twindow.activities = [ "%s" ];\n' "$activity_id" >>"$file"
    	printf '%s\n' \
    		'			delete targets[key];' \
    		'			remaining -= 1;' \
    		'			if (remaining === 0) {' \
    		'				callDBus(' \
    		'					"org.kde.KWin",' \
    		'					"/Scripting",' \
    		'					"org.kde.kwin.Scripting",' \
    		'					"unloadScript",' >>"$file"
    	printf '\t\t\t\t\t"%s"\n' "$name" >>"$file"
    	printf '%s\n' \
    		'				);' \
    		'			}' \
    		'			break;' \
    		'		}' \
    		'	}' \
    		'}' \
    		'workspace.windowAdded.connect(apply);' \
    		'workspace.windowList().forEach(apply);' >>"$file"
    	${qdbus} org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "$name" >/dev/null 2>&1 || true
    	${qdbus} org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$file" "$name" >/dev/null
    	${qdbus} org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null
    	rm -f "$file"
    }
  '';

  mkScript =
    name: body:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs =
        with pkgs;
        [
          uutils-coreutils-noprefix
          ripgrep
          foot
        ]
        ++ [ config.programs.claude-code.package ];
      text = prelude + body;
    };

  activityCreate = mkScript "plasma-activity-create" /* bash */ ''
    am SetCurrentActivity "$(new_activity)" >/dev/null
    keep_wallpaper
  '';

  activityNext = mkScript "plasma-activity-next" /* bash */ ''
    mapfile -t acts < <(am ListActivities)
    if [ "''${#acts[@]}" -lt 2 ]; then
    	am SetCurrentActivity "$(new_activity)" >/dev/null
    	keep_wallpaper
    	exit 0
    fi

    cur="$(am CurrentActivity)"
    i=0
    for a in "''${acts[@]}"; do
    	if [ "$a" = "$cur" ]; then break; fi
    	i=$((i + 1))
    done
    j=$(((i + 1) % ''${#acts[@]}))

    want="$(desktop)"
    am SetCurrentActivity "''${acts[$j]}" >/dev/null
    keep_desktop "$want"
  '';

  activityMove = mkScript "plasma-activity-move" /* bash */ ''
    id="$(new_activity)"
    kwin_js activity-move "
    	const w = workspace.activeWindow;
    	if (w) {
    		w.activities = [\"$id\"];
    	}
    "
    am SetCurrentActivity "$id" >/dev/null
    keep_wallpaper
  '';

  activityClose = mkScript "plasma-activity-close" /* bash */ ''
    cur="$(am CurrentActivity)"
    base="$(base_activity)"
    if [ "$cur" = "$base" ]; then exit 0; fi

    kwin_js activity-close "
    	for (const w of workspace.windowList()) {
    		if (w.activities.length === 1 && w.activities[0] === \"$cur\") {
    			w.activities = [\"$base\"];
    		}
    	}
    "

    am SetCurrentActivity "$base" >/dev/null
    am RemoveActivity "$cur"
  '';

  activityReap = mkScript "plasma-activity-reap" /* bash */ ''
    id="$1"
    base="$(base_activity)"
    if [ "$id" = "$base" ]; then exit 0; fi
    if [ "$id" != "$(am CurrentActivity)" ]; then exit 0; fi

    mapfile -t acts < <(am ListActivities)
    n="''${#acts[@]}"
    i=0
    for a in "''${acts[@]}"; do
    	if [ "$a" = "$id" ]; then break; fi
    	i=$((i + 1))
    done

    target="$base"
    for ((off = 1; off < n; off++)); do
    	cand="''${acts[$(((i + off) % n))]}"
    	if [ "$cand" != "$id" ]; then
    		target="$cand"
    		break
    	fi
    done

    want="$(desktop)"
    am SetCurrentActivity "$target" >/dev/null
    keep_desktop "$want"
    am RemoveActivity "$id"
  '';

  kwinScriptService =
    {
      name,
      script,
      description,
    }:
    let
      load = mkScript "plasma-${name}-load" /* bash */ ''
        ${qdbus} org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript ${name} >/dev/null 2>&1 || true
        ${qdbus} org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript ${script} ${name} >/dev/null
        ${qdbus} org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null
      '';
    in
    {
      Unit = {
        Description = description;
        PartOf = [ "graphical-session.target" ];
        After = [
          "graphical-session.target"
          "plasma-kwin_wayland.service"
        ];
      };

      Service = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = lib.getExe load;
      };

      Install.WantedBy = [ "graphical-session.target" ];
    };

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

  shifted = [
    "!"
    "@"
    "#"
    "$"
    "%"
    "^"
    "&"
    "*"
    "("
    ")"
  ];

  desktops = role.list |> builtins.length |> lib.range 1;

  launcher = script: {
    inherit (script) name;
    exec = lib.getExe script;
    noDisplay = true;
    startupNotify = false;
    type = "Application";
  };
in
{
  home.packages = [
    activityCreate
    activityNext
    activityMove
    activityClose
    wsMove
    devFlowDesktop
  ];

  systemd.user.services = {
    plasma-globalize = kwinScriptService {
      name = "globalize";
      script = globalizeScript;
      description = "keep global-role workspaces on every activity";
    };

    plasma-activity-watch = kwinScriptService {
      name = "activity-reap";
      script = reapScript;
      description = "watch activities emptied by a closing window";
    };

    "plasma-activity-reap@" = {
      Unit.Description = "auto-delete the emptied activity %i";

      Service = {
        Type = "oneshot";
        ExecStart = "${lib.getExe activityReap} %i";
      };
    };
  };

  xdg.desktopEntries = {
    "net.local.activity-create" = launcher activityCreate;
    "net.local.activity-next" = launcher activityNext;
    "net.local.activity-move" = launcher activityMove;
    "net.local.activity-close" = launcher activityClose;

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
    "services/net.local.activity-create.desktop"._launch = "Meta+`";
    "services/net.local.activity-next.desktop"._launch = "Meta+Tab";
    "services/net.local.activity-move.desktop"._launch = "Meta+~";
    "services/net.local.activity-close.desktop"._launch = "Meta+Ctrl+W";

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
