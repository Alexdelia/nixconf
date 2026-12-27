{ cacert }:
''
  agent="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36"

  request() {
  	local connect_limit started=$SECONDS status
  	for connect_limit in 0.4 0.4 15; do
  		status=0
  		curl -s -f -g -m 14 --connect-timeout "$connect_limit" --capath ${cacert.hashed}/etc/ssl/certs -A "$agent" "$@" || status=$?
  		if ((status != 28 || SECONDS - started >= 2)); then
  			break
  		fi
  	done
  	return "$status"
  }
''
