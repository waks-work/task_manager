#!/usr/bin/env bash
# =========================================================
# Omarchy About Menu - Mini Dashboard Version
# =========================================================

notify_action() {
    local msg="$1"
    notify-send "Waks About" "$msg"
    mkdir -p "$HOME/.local/share/omarchy"
    echo "$(date +'%Y-%m-%d %H:%M:%S') - $msg" >> "$HOME/.local/share/omarchy/history.log"
}

# ----------------------------
# Gather System Info
# ----------------------------
HOST=$(hostname)
KERNEL=$(uname -r)
UPTIME=$(uptime -p | sed 's/up //')
MEM=$(free -h | awk '/Mem:/ {print $3 "/" $2}')
BAT=$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null || echo "N/A")
CPU=$(lscpu | awk -F: '/Model name/ {print $2}' | sed 's/^[ \t]*//')
CORES=$(nproc)
DISK=$(df -h / | awk 'NR==2 {print $3 "/" $2 " (" $5 " used)"}')
SHELL=$(echo $SHELL)
WM=$(echo $XDG_CURRENT_DESKTOP)
PACKAGES=$(pacman -Qq | wc -l 2>/dev/null || echo "N/A")

# ----------------------------
# Options
# ----------------------------
options=(
    "System Info"
    "Mini Dashboard"
    "Installed Packages"
    "View Logs"
    "Exit"
)

notify_action "Opened About menu"

# ----------------------------
# Main Loop
# ----------------------------
while true; do
    choice=$(printf '%s\n' "${options[@]}" | walker --dmenu -p "Omarchy: ABOUT")
    case "$choice" in
        "System Info")
            info="System: $HOST
Kernel: $KERNEL
Uptime: $UPTIME
Shell: $SHELL
WM/Desktop: $WM"
            walker --dmenu -p "$info"
            ;;
        "Mini Dashboard")
            dashboard="Memory: $MEM
CPU: $CPU ($CORES cores)
Disk: $DISK
Battery: $BAT%"
            walker --dmenu -p "$dashboard"

            # Ask which detailed tool to launch
            tool=$(echo -e "Memory/CPU (htop)\nDisk (gnome-disks)\nBattery (upower)\nCancel" | walker --dmenu -p "Open tool for:")
            case "$tool" in
                "Memory/CPU (htop)")
                    wezterm -e htop
                    ;;
                "Disk (gnome-disks)")
                    if command -v gnome-disks >/dev/null 2>&1; then
                        gnome-disks
                    else
                        notify-send "Disk Utility not found"
                    fi
                    ;;
                "Battery (upower)")
                    if command -v upower >/dev/null 2>&1; then
                        wezterm -e upower -i /org/freedesktop/UPower/devices/battery_BAT0
                    else
                        notify-send "upower not found"
                    fi
                    ;;
                "Cancel"|"")
                    ;;
            esac
            ;;
        "Installed Packages")
            installed=$(pacman -Qq; yay -Qq 2>/dev/null | grep -v -xF -f <(pacman -Qq))
            printf '%s\n' "$installed" | walker --dmenu -p "Installed Packages:"
            ;;
        "View Logs")
            wezterm -e less ~/.local/share/omarchy/history.log
            ;;
        "Exit"|"")
            exit 0
            ;;
        *)
            notify_action "$choice"
            ;;
    esac
done
