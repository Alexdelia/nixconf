{
  config,
  pkgs,
  lib,
  ...
}:
let
  script = import ./script.nix { inherit config pkgs lib; };
  inherit (script) kwinScriptService role;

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
in
{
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
  };
}
