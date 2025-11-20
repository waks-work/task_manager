#!/usr/bin/env bash
notify_action() {
    local msg="$1"
    notify-send "Omarchy Update" "$msg"
    mkdir -p "$HOME/.local/share/omarchy"
    echo "$(date +'%Y-%m-%d %H:%M:%S') - $msg" >> "$HOME/.local/share/omarchy/history.log"
}

options="Update System\nUpdate AUR\nSync Dotfiles\nBack"
choice=$(echo -e "$options" | walker --dmenu -p "Omarchy: Update")

case "$choice" in
    "Update System")
        # Preview outdated system packages
        outdated=$(pacman -Qu)
        if [[ -n "$outdated" ]]; then
            echo -e "$outdated" | walker --dmenu -p "System packages to update:"
            read -p "Proceed with system update? (y/N): " confirm
            [[ "$confirm" =~ ^[Yy]$ ]] && wezterm -e sudo pacman -Syu &
        else
            notify_action "System is already up-to-date"
        fi
        ;;
    "Update AUR")
        outdated=$(yay -Qu 2>/dev/null)
        if [[ -n "$outdated" ]]; then
            echo -e "$outdated" | walker --dmenu -p "AUR packages to update:"
            read -p "Proceed with AUR update? (y/N): " confirm
            [[ "$confirm" =~ ^[Yy]$ ]] && wezterm -e yay -Syu &
        else
            notify_action "AUR packages are already up-to-date"
        fi
        ;;
    "Sync Dotfiles")
        changes=$(git -C ~/.dotfiles fetch --dry-run 2>&1)
        if [[ -n "$changes" ]]; then
            echo -e "$changes" | walker --dmenu -p "Dotfiles changes available:"
            read -p "Proceed with syncing dotfiles? (y/N): " confirm
            [[ "$confirm" =~ ^[Yy]$ ]] && git -C ~/.dotfiles pull
        else
            notify_action "Dotfiles already up-to-date"
        fi
        ;;
    "Back") bash ~/.local/scripts/waks_manager/menu-main.sh ;;
    *) exit 0 ;;
esac
