{ pkgs }:
let
  fake =
    name: text:
    pkgs.writeShellApplication {
      inherit name text;
      runtimeInputs = [ pkgs.uutils-coreutils-noprefix ];
    };
in
[
  (fake "fake-menu" ''
    question=''${2:-$1}
    [[ $1 == search ]] || cat >"$FAKE_DESKTOP_DIR/$question.offered"
    [[ ! -f $FAKE_DESKTOP_DIR/$question.delay ]] || sleep "$(<"$FAKE_DESKTOP_DIR/$question.delay")"
    printf 'menu %s\n' "$question" >>"$FAKE_CURL_DIR/log"
    [[ ! -f $FAKE_DESKTOP_DIR/$question ]] || cat "$FAKE_DESKTOP_DIR/$question"
  '')
  (fake "rofi" ''
    head -n 1
  '')
  (fake "mpv" ''
    printf '%s\n' "$@" >"$FAKE_DESKTOP_DIR/mpv"
    printf 'played\n' >>"$FAKE_DESKTOP_DIR/mpv.log"
    printf 'AV: 00:22:00 / 00:24:00 (%s%%)\n' "$(<"$FAKE_DESKTOP_DIR/position")"
  '')
  (fake "notify-send" ''
    printf '%s\n' "$*" >>"$FAKE_DESKTOP_DIR/notification"
  '')
]
