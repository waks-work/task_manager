#!/usr/bin/env bash

WALLPAPER_DIR="$HOME/Pictures/Wallpapers"
wallpapers=$(ls "$WALLPAPER_DIR")
choice=$(echo "$wallpapers" | walker --dmenu -p "Select Wallpaper:")

if [ -z "$choice" ]; then exit 0; fi

WALLPAPER="$WALLPAPER_DIR/$choice"
~/.local/scripts/system/change-wallpaper.sh "$WALLPAPER"

notify-send "Omarchy Style" "Wallpaper applied: $choice"
echo "$(date +'%Y-%m-%d %H:%M:%S') - Wallpaper applied: $choice" >> ~/.local/share/omarchy/history.log
read -p "Press enter to continue..."
