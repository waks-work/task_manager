#!/usr/bin/env bash
# =========================================================
# Omarchy Install Menu
# =========================================================

notify_action() {
    local msg="$1"
    notify-send "Omarchy Install" "$msg"
    mkdir -p "$HOME/.local/share/omarchy"
    echo "$(date +'%Y-%m-%d %H:%M:%S') - $msg" >> "$HOME/.local/share/omarchy/history.log"
}

# Prompt for operation
operation=$(echo -e "Install Package\nView Installed Packages\nCancel" | walker --dmenu -p "Select Operation:")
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

# Prompt for package name (allow multi-select)
pkg=$(printf '' | walker --dmenu -p "Install package(s) (comma separated):")
[ -z "$pkg" ] && exit 0

# Split multiple packages if comma-separated
IFS=',' read -ra pkgs <<< "$pkg"

# Prompt for source
source=$(echo -e "Official Repo\nAUR\nCustom URL\nCancel" | walker --dmenu -p "Source for selected package(s)?")
[[ -z "$source" || "$source" == "Cancel" ]] && exit 0

for p in "${pkgs[@]}"; do
    p=$(echo "$p" | xargs) # trim spaces
    case "$source" in
        "Official Repo")
            notify_action "Installing $p from Official Repo"
            wezterm -e sudo pacman -S "$p"
            ;;
        "AUR")
            notify_action "Installing $p from AUR"
            wezterm -e yay -S "$p"
            ;;
        "Custom URL")
            notify_action "Installing $p from Custom URL"
            echo "Implement custom install command for $p"
            ;;
    esac
    notify_action "Installed: $p"
done
