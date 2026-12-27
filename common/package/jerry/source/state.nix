''
  open_event() {
  	mkfifo "$directory/event" 2>/dev/null || true
  	exec {event}<>"$directory/event"
  }

  publish() {
  	local draft="$directory/$1.$BASHPID"
  	cat >"$draft"
  	mv "$draft" "$directory/$1"
  	printf '\n' >&"$event"
  }

  publish_no_stream() {
  	publish "$1.entry" </dev/null
  }

  publish_stream() {
  	printf '%s\n' "$2" "$3" "$4" "$5" | publish "$1.entry"
  }
''
