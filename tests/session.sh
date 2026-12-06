#!/usr/bin/bash
set -euo pipefail
session=$(cd -- "$(dirname "$0")/../session" && pwd)
bwrap --unshare-all --die-with-parent --ro-bind / / --dev /dev --proc /proc \
  --tmpfs /tmp --tmpfs /run --tmpfs /usr/share --dir /usr/share/omarchy-native-boot-logo \
  --ro-bind "$session" /usr/share/omarchy-native-boot-logo/session --chdir /tmp \
  --clearenv --setenv HOME /tmp/home --setenv PATH /usr/bin -- /usr/bin/bash -eu -o pipefail <<'SH'
app=/usr/share/omarchy-native-boot-logo/session
link=$HOME/.config/default/hypr/autostart.lua
mkdir -p "${link%/*}"
echo '-- unrelated autostart' >"$link"
if "$app/native-boot-logo-user" enable; then echo 'overwrote foreign config' >&2; exit 1; fi
"$app/native-boot-logo-user" disable; grep -Fxq -- '-- unrelated autostart' "$link"
rm "$link"
"$app/native-boot-logo-user" enable; "$app/native-boot-logo-user" enable
[[ $(readlink "$link") == "$app/autostart.lua" ]]
export OMARCHY_PATH=/tmp/stock XDG_RUNTIME_DIR=/tmp/runtime
mkdir -p "$OMARCHY_PATH"/{default/hypr,bin} "$XDG_RUNTIME_DIR"
printf '%s\n' 'hl.exec_cmd("omarchy-launch-shell")' 'hl.exec_cmd("keep-this", { extra = true })' >"$OMARCHY_PATH/default/hypr/autostart.lua"
lua - "$link" <<'LUA'
local calls = {}
hl = { exec_cmd = function(...) table.insert(calls, {...}) end }
dofile(arg[1]); assert(#calls == 2)
assert(calls[1][1] == 'exec /usr/share/omarchy-native-boot-logo/session/launch-shell')
assert(calls[2][1] == 'keep-this' and calls[2][2].extra)
LUA
printf '#!/bin/sh\nprintf "stock:%%s\\n" "$1"\n' >"$OMARCHY_PATH/bin/omarchy-launch-shell"
chmod 755 "$OMARCHY_PATH/bin/omarchy-launch-shell"
test "$("$app/launch-shell" original-argument)" = stock:original-argument
mkdir /run/omarchy-native-boot-logo
printf '%064d  bin/omarchy-launch-shell\n' 0 >/run/omarchy-native-boot-logo/stock.sha256
test "$("$app/launch-shell" stale-boot)" = stock:stale-boot
"$app/native-boot-logo-user" disable; test ! -L "$link"
echo 'PASS: per-user opt-in, foreign config preserved, stock startup list and fallback on missing or stale handoff.'
SH
