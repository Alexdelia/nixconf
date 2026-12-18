{
  config,
  pkgs,
  lib,
  ...
}:
let
  script = import ./script.nix { inherit config pkgs lib; };
  inherit (script) launcher mkScript;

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
in
{
  home.packages = [
    activityCreate
    activityNext
    activityMove
    activityClose
  ];

  systemd.user.services."plasma-activity-reap@" = {
    Unit.Description = "auto-delete the emptied activity %i";

    Service = {
      Type = "oneshot";
      ExecStart = "${lib.getExe activityReap} %i";
    };
  };

  xdg.desktopEntries = {
    "net.local.activity-create" = launcher activityCreate;
    "net.local.activity-next" = launcher activityNext;
    "net.local.activity-move" = launcher activityMove;
    "net.local.activity-close" = launcher activityClose;
  };

  programs.plasma.shortcuts = {
    "services/net.local.activity-create.desktop"._launch = "Meta+`";
    "services/net.local.activity-next.desktop"._launch = "Meta+Tab";
    "services/net.local.activity-move.desktop"._launch = "Meta+~";
    "services/net.local.activity-close.desktop"._launch = "Meta+Ctrl+W";
  };
}
