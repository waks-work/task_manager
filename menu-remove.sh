#!/usr/bin/env bash
# =========================================================
# Omarchy Remove Menu
# =========================================================

notify_action() {
    local msg="$1"
    notify-send "Omarchy Remove" "$msg"
    mkdir -p "$HOME/.local/share/omarchy"
    echo "$(date +'%Y-%m-%d %H:%M:%S') - $msg" >> "$HOME/.local/share/omarchy/history.log"
}

# Prompt for operation
operation=$(echo -e "Remove Package\nView Installed Packages\nCancel" | walker --dmenu -p "Select Operation:")
[[ -z "$operation" || "$operation" == "Cancel" ]] && exit 0

if [[ "$operation" == "View Installed Packages" ]]; then
    source_filter=$(echo -e "All\nOfficial Repo\nAUR\nCancel" | walker --dmenu -p "Filter by source:")
    [[ -z "$source_filter" || "$source_filter" == "Cancel" ]] && exit 0

    case "$source_filter" in
        "All")
            installed=$(pacman -Qq; yay -Qq 2>/dev/null | grep -v -xF -f <(pacman -Qq))
            ;;
        "Official Repo")
            installed=$(pacman -Qq)
            ;;
        "AUR")
            installed=$(yay -Qq 2>/dev/null | grep -v -xF -f <(pacman -Qq))
            ;;
    esac

    printf '%s\n' "$installed" | walker --dmenu -p "Installed Packages:"
    exit 0
fi

# Filter installed packages first
installed=$(pacman -Qq; yay -Qq 2>/dev/null | grep -v -xF -f <(pacman -Qq))
pkg=$(printf '%s\n' "$installed" | walker --dmenu -p "Select package(s) to remove (comma separated):")
[ -z "$pkg" ] && exit 0

IFS=',' read -ra pkgs <<< "$pkg"

# Prompt for source
source=$(echo -e "Official Repo\nAUR\nCustom URL\nCancel" | walker --dmenu -p "Source for selected package(s)?")
[[ -z "$source" || "$source" == "Cancel" ]] && exit 0

for p in "${pkgs[@]}"; do
    p=$(echo "$p" | xargs)
    case "$source" in
        "Official Repo")
            notify_action "Removing $p from Official Repo"
            wezterm -e sudo pacman -R "$p"
            ;;
        "AUR")
            notify_action "Removing $p from AUR"
            wezterm -e yay -R "$p"
            ;;
        "Custom URL")
            notify_action "Removing $p from Custom URL"
            echo "Implement custom removal command for $p"
            ;;
    esac
    notify_action "Removed: $p"
done
