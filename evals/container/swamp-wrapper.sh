#!/bin/sh
# Installed as /usr/local/bin/swamp. Swamp reads its sign-in from
# $HOME/.config/swamp, and every eval run gets a fresh HOME. Environment
# variables do not reach the agent's sandboxed Bash, so the sign-in comes from
# files mounted read-only at /run/swamp-auth and is copied into the current HOME
# the first time swamp runs there. run.sh removes the copies from kept runs.
cfg="$HOME/.config/swamp"
if [ ! -f "$cfg/auth.json" ] && [ -r /run/swamp-auth/auth.json ]; then
  mkdir -p "$cfg"
  for f in auth.json auth_verified.json; do
    [ -r "/run/swamp-auth/$f" ] && cp "/run/swamp-auth/$f" "$cfg/$f" && chmod 600 "$cfg/$f"
  done
fi
exec /opt/swamp/bin/swamp "$@"
