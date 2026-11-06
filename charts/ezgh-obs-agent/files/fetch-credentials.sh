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
  # The ServiceAccount token goes only to the pod identity agent (or 127.0.0.1), over http.
  rest=${uri#http://}
  hostport=${rest%%/*}
  case $rest in */*) path=/${rest#*/} ;; *) path=/ ;; esac
  case $hostport in
    169.254.170.23 | 169.254.170.23:*) host=169.254.170.23 ;;
    "[fd65:7a67:6800::23]" | "[fd65:7a67:6800::23]":*) host=fd65:7a67:6800::23 ;;
    127.0.0.1 | 127.0.0.1:*) host=127.0.0.1 ;;
    *) host= ;;
  esac
  case $hostport in
    *]:* | [!\[]*:*) port=${hostport##*:} ;;
    *) port=80 ;;
  esac
  [ "$rest" != "$uri" ] || host=
  case $port in "" | *[!0-9]*) host= ;; esac
  case $path in *[!A-Za-z0-9._~/?=\&%:-]*) host= ;; esac
  if [ -z "$host" ]; then
    echo "refusing EZGH_CONTAINER_CREDENTIALS_FULL_URI: not the pod identity agent" >&2
    return 1
  fi
  # Read afresh each time: kubelet rotates the token.
  token=$(cat "$file") || return 1
  # printf is a shell builtin, so the token is never in a process's argv (/proc/<pid>/cmdline).
  # HTTP/1.0 over nc: no chunked answers, and no redirect can carry the token elsewhere.
  response=$(printf 'GET %s HTTP/1.0\r\nHost: %s\r\nAuthorization: Bearer %s\r\n\r\n' "$path" "$hostport" "$token" |
    nc -w 10 "$host" "$port") || return 1
  status=$(printf '%s\n' "$response" | head -n 1 | tr -d '\r')
  case $status in
    "HTTP/1.0 200"* | "HTTP/1.1 200"*) ;;
    *)
      echo "the pod identity agent answered: ${status:-nothing}" >&2
      return 1
      ;;
  esac
  key=$(printf '%s\n' "$response" | sed -n 's/.*"apiKey"[[:space:]]*:[[:space:]]*"\(ezgh_[A-Za-z0-9]\{40\}\)".*/\1/p' | head -n 1)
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
