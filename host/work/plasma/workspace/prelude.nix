{
  config,
  pkgs,
  ttyIndex,
  tuiIndex,
}:
let
  qdbus = "${pkgs.kdePackages.qttools}/bin/qdbus";
  wallpaper = toString config.programs.plasma.workspace.wallpaper;
in
''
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
  	{
  		printf '%s\n' \
  			'const targets = {'
  		printf '\t"%s": { desktop: %s },\n' "$tty_app" ${toString ttyIndex}
  		printf '\t"%s": { desktop: %s }\n' "$tui_app" ${toString tuiIndex}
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
  			'			}'
  		printf '\t\t\twindow.activities = [ "%s" ];\n' "$activity_id"
  		printf '%s\n' \
  			'			delete targets[key];' \
  			'			remaining -= 1;' \
  			'			if (remaining === 0) {' \
  			'				callDBus(' \
  			'					"org.kde.KWin",' \
  			'					"/Scripting",' \
  			'					"org.kde.kwin.Scripting",' \
  			'					"unloadScript",'
  		printf '\t\t\t\t\t"%s"\n' "$name"
  		printf '%s\n' \
  			'				);' \
  			'			}' \
  			'			break;' \
  			'		}' \
  			'	}' \
  			'}' \
  			'workspace.windowAdded.connect(apply);' \
  			'workspace.windowList().forEach(apply);'
  	} >"$file"
  	${qdbus} org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "$name" >/dev/null 2>&1 || true
  	${qdbus} org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$file" "$name" >/dev/null
  	${qdbus} org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null
  	rm -f "$file"
  }
''
