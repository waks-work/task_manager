#!/usr/bin/env bash

options="Gaps\nCompositor\nBar\nFloating Mode\nBack"
choice=$(echo -e "$options" | walker --dmenu -p "Omarchy: Toggle")

case "$choice" in
  "Gaps") hyprctl keyword general:gaps_in 0 ;;
  "Compositor") pkill -USR1 waybar ;;
  "Bar") killall -SIGUSR1 waybar ;;
  "Floating Mode") hyprctl dispatch togglefloating ;;
  "Back") bash ~/.local/scripts/waks_manager/menu-main.sh ;;
  *) exit 0 ;;
esac
