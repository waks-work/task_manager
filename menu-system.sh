#!/usr/bin/env bash
# =========================================================
# Omarchy System Menu
# =========================================================

notify_action() {
    local msg="$1"
    notify-send "Omarchy System" "$msg"
    mkdir -p "$HOME/.local/share/omarchy"
    echo "$(date +'%Y-%m-%d %H:%M:%S') - $msg" >> "$HOME/.local/share/omarchy/history.log"
}

options="Shutdown\nReboot\nLogout\nSuspend\nLock\nBack"
choice=$(echo -e "$options" | walker --dmenu -p "Omarchy: System")

case "$choice" in
    "Shutdown")
        notify_action "Shutting down"
        systemctl poweroff
        ;;
    "Reboot")
        notify_action "Rebooting"
        systemctl reboot
        ;;
    "Logout")
        notify_action "Logging out"
        hyprctl dispatch exit
        ;;
    "Suspend")
        notify_action "Suspending"
        systemctl suspend
        ;;
    "Lock")
        notify_action "Locking screen"
        hyprlock &
        ;;
    "Back") bash ~/.local/scripts/waks_manager/menu-main.sh ;;
    *) exit 0 ;;
esac
