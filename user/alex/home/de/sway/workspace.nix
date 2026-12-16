{
  config,
  pkgs,
  lib,
  ...
}:
let
  role = import ./role.nix;

  inherit (config.wayland.windowManager.sway.config) modifier;

  mediaEnabled = config.hostOption.spec.monitor |> lib.attrValues |> lib.any (m: m.media);

  prelude = ''
    state="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/sway-activity"
    mkdir -p "$state"
    [ -f "$state/list" ] || printf 'default\n' >"$state/list"
    [ -f "$state/current" ] || printf 'default\n' >"$state/current"

    role=(${lib.concatStringsSep " " role.list})
    global_from=${toString role.globalFrom}

    ws_name() {
    	local i="$1"
    	local act="$2"
    	local name="''${role[$((i - 1))]}"
    	if [ "$i" -ge "$global_from" ]; then
    		printf '%s' "$name"
    	else
    		printf '%s:%s' "$act" "$name"
    	fi
    }

    cur() { printf '%s' "$(<"$state/current")"; }

    cur_role() {
    	local suffix ri k r
    	suffix="$(swaymsg -t get_workspaces | jaq -r '.[] | select(.focused).name')"
    	suffix="''${suffix##*:}"
    	ri=1
    	k=0
    	for r in "''${role[@]}"; do
    		k=$((k + 1))
    		if [ "$r" = "$suffix" ]; then ri="$k"; break; fi
    	done
    	if [ "$ri" -ge "$global_from" ]; then ri=1; fi
    	printf '%s' "$ri"
    }

    role_index() {
    	local k=1 r
    	for r in "''${role[@]}"; do
    		if [ "$r" = "$1" ]; then
    			printf '%s' "$k"
    			return 0
    		fi
    		k=$((k + 1))
    	done
    	return 1
    }

    activity_new() {
    	local id
    	id="''${1:-branch-$(date +%H%M%S)}"
    	rg -qFx "$id" "$state/list" || printf '%s\n' "$id" >>"$state/list"
    	printf '%s' "$id"
    }

    activity_rename() {
    	local old="$1" new="$2" i
    	[ "$old" = "$new" ] && return 0
    	for ((i = 1; i < global_from; i++)); do
    		swaymsg "rename workspace \"$(ws_name "$i" "$old")\" to \"$(ws_name "$i" "$new")\"" >/dev/null || true
    	done
    	rg -vFx "$old" "$state/list" >"$state/list.tmp" || true
    	if ! rg -qFx "$new" "$state/list.tmp"; then
    		printf '%s\n' "$new" >>"$state/list.tmp"
    	fi
    	mv "$state/list.tmp" "$state/list"
    	if [ "$(cur)" = "$old" ]; then
    		printf '%s\n' "$new" >"$state/current"
    	fi
    }

    activity_activate() {
    	local act="$1"
    	if ! rg -qFx "$act" "$state/list"; then
    		printf 'no such activity: %s\n' "$act" >&2
    		return 1
    	fi
    	activity_enter "$act"
    }

    activity_next() {
    	local acts n c i a
    	mapfile -t acts <"$state/list"
    	n="''${#acts[@]}"
    	if [ "$n" -lt 2 ]; then activity_new; return; fi
    	c="$(cur)"
    	i=0
    	for a in "''${acts[@]}"; do
    		if [ "$a" = "$c" ]; then break; fi
    		i=$((i + 1))
    	done
    	printf '%s' "''${acts[$(((i + 1) % n))]}"
    }

    activity_enter() {
    	local act="$1" target
    	target="$(ws_name "$(cur_role)" "$act")"
    	printf '%s\n' "$act" >"$state/current"
    	swaymsg workspace "$target" >/dev/null
    }

    activity_carry() {
    	local act="$1" target
    	target="$(ws_name "$(cur_role)" "$act")"
    	swaymsg "move container to workspace \"$target\"" >/dev/null
    	printf '%s\n' "$act" >"$state/current"
    	swaymsg workspace "$target" >/dev/null
    }

    # empty = no window in the activity's per-activity workspaces (globals don't count)
    activity_empty() {
    	local act="$1" cnt
    	cnt="$(swaymsg -t get_tree | jaq --arg p "$act:" '
    		[ recurse(.nodes[]?, .floating_nodes[]?)
    			| select(.type == "workspace" and (.name | startswith($p)))
    			| recurse(.nodes[]?, .floating_nodes[]?)
    			| select((.type == "con" or .type == "floating_con") and (.nodes | length) == 0)
    		] | length')"
    	[ "$cnt" -eq 0 ]
    }
  '';

  mkScript =
    name: body:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs =
        (with pkgs; [
          sway
          jaq
          uutils-coreutils-noprefix
          ripgrep
          foot
        ])
        ++ [ config.programs.claude-code.package ];
      inheritPath = false;
      excludeShellChecks = [ "SC2016" ];
      text = prelude + body;
    };

  wsSwitch = mkScript "sway-ws-switch" /* bash */ ''
    swaymsg workspace "$(ws_name "$1" "$(cur)")" >/dev/null
  '';

  wsMove = mkScript "sway-ws-move" /* bash */ ''
    name="$(ws_name "$1" "$(cur)")"
    swaymsg "move container to workspace \"$name\"" >/dev/null
    swaymsg workspace "$name" >/dev/null
  '';

  # super+shift+0 toggles the focused window between browser (role 10) and media
  wsMoveMedia = mkScript "sway-ws-move-media" /* bash */ ''
    media_enabled=${if mediaEnabled then "1" else "0"}
    browser="$(ws_name 10 "$(cur)")"
    focused="$(swaymsg -t get_workspaces | jaq -r '.[] | select(.focused).name')"

    if [ "$focused" = media ]; then
    	target="$browser"
    elif [ "$focused" = "$browser" ] && [ "$media_enabled" = 1 ]; then
    	target=media
    else
    	target="$browser"
    fi

    swaymsg "move container to workspace \"$target\"" >/dev/null
    swaymsg workspace "$target" >/dev/null
  '';

  activityCreate = mkScript "sway-activity-create" /* bash */ ''
    activity_enter "$(activity_new)"
  '';

  activityMove = mkScript "sway-activity-move" /* bash */ ''
    activity_carry "$(activity_new)"
  '';

  activityCycle = mkScript "sway-activity-cycle" /* bash */ ''
    activity_enter "$(activity_next)"
  '';

  activityCycleMove = mkScript "sway-activity-cycle-move" /* bash */ ''
    activity_carry "$(activity_next)"
  '';

  activityClose = mkScript "sway-activity-close" /* bash */ ''
    c="$(cur)"
    if [ "$c" = default ]; then exit 0; fi

    last=$((global_from - 1))
    for i in $(seq 1 "$last"); do
    	from="$(ws_name "$i" "$c")"
    	to="$(ws_name "$i" default)"
    	mapfile -t ids < <(swaymsg -t get_tree | jaq -r --arg ws "$from" '
    		recurse(.nodes[]?, .floating_nodes[]?)
    		| select(.type == "workspace" and .name == $ws)
    		| recurse(.nodes[]?, .floating_nodes[]?)
    		| select((.type == "con" or .type == "floating_con") and (.nodes | length) == 0)
    		| .id')
    	for id in "''${ids[@]}"; do
    		swaymsg "[con_id=$id] move container to workspace \"$to\"" >/dev/null
    	done
    done

    rg -vFx "$c" "$state/list" >"$state/list.tmp"
    mv "$state/list.tmp" "$state/list"
    printf 'default\n' >"$state/current"
    swaymsg workspace "$(ws_name 1 default)" >/dev/null
  '';

  activityReap = mkScript "sway-activity-reap" /* bash */ ''
    reap() {
    	local c ri m idx off cand target
    	c="$(cur)"
    	[ "$c" = default ] && return 0
    	activity_empty "$c" || return 0

    	mapfile -t acts <"$state/list"
    	m="''${#acts[@]}"
    	idx=0
    	for ((k = 0; k < m; k++)); do
    		if [ "''${acts[$k]}" = "$c" ]; then idx="$k"; break; fi
    	done

    	ri="$(cur_role)"
    	rg -vFx "$c" "$state/list" >"$state/list.tmp"
    	mv "$state/list.tmp" "$state/list"

    	target=default
    	for ((off = 1; off < m; off++)); do
    		cand="''${acts[$(((idx + off) % m))]}"
    		if [ "$cand" != "$c" ]; then target="$cand"; break; fi
    	done

    	printf '%s\n' "$target" >"$state/current"
    	swaymsg workspace "$(ws_name "$ri" "$target")" >/dev/null
    }

    swaymsg -t subscribe -m '["window"]' | while read -r ev; do
    	[ "$(jaq -r '.change' <<<"$ev")" = close ] || continue
    	reap
    done
  '';

  devFlowDesktop = mkScript "dev-flow-desktop" /* bash */ ''
    wait_for_window() {
    	local app="$1" i
    	for ((i = 0; i < 100; i++)); do
    		if swaymsg -t get_tree | jaq -e --arg app "$app" '.. | objects | select(.app_id? == $app) | true' >/dev/null 2>&1; then
    			return 0
    		fi
    		sleep 0.05
    	done
    	return 1
    }

    launch_on_role() {
    	local act="$1" role_name="$2" app="$3" dir="$4" target
    	shift 4
    	target="$(ws_name "$(role_index "$role_name")" "$act")"
    	swaymsg workspace "$target" >/dev/null
    	foot --app-id="$app" --working-directory="$dir" "$@" >/dev/null 2>&1 &
    	wait_for_window "$app"
    }

    command="$1"
    shift
    case "$command" in
    	current)
    		cur
    		printf '\n'
    		;;
    	rename)
    		activity_rename "$1" "$2"
    		;;
    	activate)
    		activity_activate "$1"
    		;;
    	open)
    		name="$1"
    		dir="$2"
    		shift 2
    		if [ "$1" = "--" ]; then shift; fi
    		command -v foot >/dev/null || { printf 'foot: not found\n' >&2; exit 1; }
    		command -v claude >/dev/null || { printf 'claude: not found\n' >&2; exit 1; }
    		[ -d "$dir" ] || { printf 'directory not found: %s\n' "$dir" >&2; exit 1; }
    		activity_new "$name" >/dev/null
    		activity_enter "$name"
    		suffix="$$-$(date +%s)"
    		app_tty="dev-flow-tty-$suffix"
    		app_tui="dev-flow-tui-$suffix"
    		launch_on_role "$name" tty "$app_tty" "$dir" || { printf 'foot: window did not open\n' >&2; exit 1; }
    		launch_on_role "$name" tui "$app_tui" "$dir" claude "$@" || { printf 'claude: window did not open\n' >&2; exit 1; }
    		;;
    	*)
    		printf 'unknown desktop command: %s\n' "$command" >&2
    		exit 64
    		;;
    esac
  '';

  gridBind =
    lib.range 1 10
    |> lib.concatMap (
      i:
      let
        key = if i == 10 then "0" else toString i;
      in
      [
        {
          name = "${modifier}+${key}";
          value = "exec ${wsSwitch}/bin/sway-ws-switch ${toString i}";
        }
        {
          name = "${modifier}+Shift+${key}";
          value = "exec ${wsMove}/bin/sway-ws-move ${toString i}";
        }
      ]
    )
    |> lib.listToAttrs;

  activityBind = {
    "${modifier}+grave" = "exec ${activityCreate}/bin/sway-activity-create";
    "${modifier}+Shift+grave" = "exec ${activityMove}/bin/sway-activity-move";
    "${modifier}+Tab" = "exec ${activityCycle}/bin/sway-activity-cycle";
    "${modifier}+Shift+Tab" = "exec ${activityCycleMove}/bin/sway-activity-cycle-move";
    "${modifier}+Control+w" = "exec ${activityClose}/bin/sway-activity-close";
  };

  mediaToggleBind."${modifier}+Shift+0" = "exec ${wsMoveMedia}/bin/sway-ws-move-media";
in
{
  config = lib.mkIf config.wayland.windowManager.sway.enable {
    home.packages = [
      wsSwitch
      wsMove
      wsMoveMedia
      activityCreate
      activityMove
      activityCycle
      activityCycleMove
      activityClose
      devFlowDesktop
    ];

    wayland.windowManager.sway.config.keybindings = lib.mkOptionDefault (
      gridBind // activityBind // mediaToggleBind
    );

    systemd.user.services.sway-activity-reap = {
      Unit = {
        Description = "auto-delete empty sway activity";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
      };

      Service = {
        ExecStart = "${activityReap}/bin/sway-activity-reap";
        Restart = "on-failure";
      };

      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
