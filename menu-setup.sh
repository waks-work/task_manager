#!/usr/bin/env bash
# =========================================================
# Omarchy Setup Menu
# =========================================================

notify_action() {
    local msg="$1"
    notify-send "Omarchy Setup" "$msg"
    mkdir -p "$HOME/.local/share/omarchy"
    echo "$(date +'%Y-%m-%d %H:%M:%S') - $msg" >> "$HOME/.local/share/omarchy/history.log"
}

options="Audio\nNetwork\nDisplay\nPackages\nBack"
choice=$(echo -e "$options" | walker --dmenu -p "Omarchy: Setup")

case "$choice" in
    "Audio")
        notify_action "Opening Audio Settings"
        pavucontrol &
        ;;
    "Network")
        notify_action "Opening Network Settings"
        nm-connection-editor &
        ;;
    "Display")
        notify_action "Showing Display Info"
        hyprctl monitors
        ;;
    "Packages")
        notify_action "Updating Packages"
        wezterm -e yay -Syu &
        ;;
    "Back") bash ~/.local/scripts/waks_manager/menu-main.sh ;;
    *) exit 0 ;;
esac
