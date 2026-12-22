#!/bin/sh
# Safety net: if IME state is US (IME off) but fcitx5 is running anyway
# (autostart/D-Bus resurrection), kill it so plain squeekboard input works.
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
state=$(cat "$HOME/.local/state/ime-switch/state" 2>/dev/null || echo keyboard-us)
if [ "$state" = keyboard-us ] && pgrep -x fcitx5 >/dev/null 2>&1; then
  systemctl --user stop fcitx5 app-org.fcitx.Fcitx5@autostart.service 2>/dev/null
  pkill -x fcitx5 2>/dev/null
  sleep 1
  pkill -9 -x fcitx5 2>/dev/null
  logger -t ime-watchdog "killed stray fcitx5 while state=keyboard-us" 2>/dev/null
fi
