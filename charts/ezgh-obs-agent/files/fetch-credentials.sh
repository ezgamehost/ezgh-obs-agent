#!/bin/sh
# Usage: fetch.sh <key file> [--loop]
# Fetches this pod's EZGH API key from the cluster's pod identity agent into <key file>. With
# --loop, refreshes it every 300 s (5 s after a failure), keeping the last key on a failure.
set -u
out=$1
umask 077

fetch() {
  uri=${EZGH_CONTAINER_CREDENTIALS_FULL_URI:-}
  file=${EZGH_CONTAINER_AUTHORIZATION_TOKEN_FILE:-}
  if [ -z "$uri" ] || [ -z "$file" ]; then
    echo "pod identity isn't set up for this pod's ServiceAccount" >&2
    return 1
  fi
  # The ServiceAccount token goes only to the pod identity agent or loopback, over http.
  rest=${uri#http://}
  hostport=${rest%%/*}
  hostport=${hostport%%\?*}
  hostport=${hostport%%#*}
  case $hostport in
    \[*) host="${hostport%%]*}]" ;;
    *) host=${hostport%%:*} ;;
  esac
  port=${hostport#"$host"}
  ok=1
  [ "$rest" != "$uri" ] || ok=
  case $port in
    "") ;;
    : | :*[!0-9]*) ok= ;;
    :*) ;;
    *) ok= ;;
  esac
  case $host in
    169.254.170.23 | "[fd65:7a67:6800::23]" | localhost | "[::1]") ;;
    127.*.*.*) case $host in *[!0-9.]* | *.*.*.*.*) ok= ;; esac ;;
    *) ok= ;;
  esac
  if [ -z "$ok" ]; then
    echo "refusing EZGH_CONTAINER_CREDENTIALS_FULL_URI: not the pod identity agent" >&2
    return 1
  fi
  # Read afresh each time: kubelet rotates the token.
  token=$(cat "$file") || return 1
  body=$(wget -q -T 10 -Y off -O - --header "Authorization: Bearer $token" "$uri") || return 1
  key=$(printf '%s\n' "$body" | sed -n 's/.*"apiKey"[[:space:]]*:[[:space:]]*"\(ezgh_[A-Za-z0-9]\{40\}\)".*/\1/p' | head -n 1)
  if [ -z "$key" ]; then
    echo "the pod identity agent's answer has no API key" >&2
    return 1
  fi
  printf '%s' "$key" > "$out.tmp" && mv -f "$out.tmp" "$out"
}

if [ "${2:-}" = "--loop" ]; then
  trap 'exit 0' TERM INT
  delay=300
  while :; do
    sleep "$delay" &
    wait $!
    if fetch; then delay=300; else delay=5; fi
  done
fi
fetch
