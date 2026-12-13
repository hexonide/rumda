#!/usr/bin/env bash

flag=/tmp/notif_muted
keep=0
[ "$1" = "--keep" ] && keep=1

toggle() {
  for pid in $(pgrep -x quickshell); do
    qs ipc --pid "$pid" call notifications toggle >/dev/null 2>&1 && return 0
  done
  return 1
}

if [ -f "$flag" ]; then
  toggle && rm -f "$flag"
  exit
fi

toggle || exit 1
echo $$ > "$flag"

if [ "$keep" -eq 0 ]; then
  ( sleep 10; [ "$(cat "$flag" 2>/dev/null)" = "$$" ] && toggle && rm -f "$flag" ) >/dev/null 2>&1 &
  disown
fi
