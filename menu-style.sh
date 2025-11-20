#!/usr/bin/env bash
# =========================================================
# Omarchy Style Menu
# =========================================================

# ----------------------------
# Helper function for notifications & logging
# ----------------------------
notify_action() {
    local msg="$1"
    notify-send "Omarchy Style" "$msg"
    mkdir -p "$HOME/.local/share/omarchy"
    echo "$(date +'%Y-%m-%d %H:%M:%S') - $msg" >> "$HOME/.local/share/omarchy/history.log"
}

# ----------------------------
# Directories
# ----------------------------
THEMES_DIR="$HOME/.config/walker/omarchy/themes"
WALLPAPERS_DIR="$HOME/Pictures/Wallpapers"
FONTS_DIR="$HOME/.config/walker/omarchy/fonts"

# ----------------------------
# Load entries dynamically
# ----------------------------
themes=($(find "$THEMES_DIR" -maxdepth 1 -mindepth 1 -type d | xargs -n1 basename))
wallpapers=($(find "$WALLPAPERS_DIR" -type f \( -iname "*.jpg" -o -iname "*.png" \) | xargs -n1 basename))
fonts=($(find "$FONTS_DIR" -maxdepth 1 -type f | xargs -n1 basename))
options=("Themes" "Wallpapers" "Fonts" "Back")

# ----------------------------
# Functions
# ----------------------------
apply_theme() {
    notify_action "Selecting Theme..."
    theme_choice=$(printf '%s\n' "${themes[@]}" | walker --dmenu -p "Choose Theme")
    if [[ -n "$theme_choice" ]]; then
        theme_path="$THEMES_DIR/$theme_choice"
        wp=$(find "$theme_path" -type f \( -iname "*.jpg" -o -iname "*.png" \) ! -iname "preview*" ! -iname "thumb*" | head -n1)
        if [[ -f "$wp" ]]; then
            apply_wp=$(echo -e "Yes\nNo" | walker --dmenu -p "Apply theme wallpaper too?")
            if [[ "$apply_wp" == "Yes" ]]; then
                swww img "$wp" --transition-fps 60 --transition-type=random --transition-duration=3
            fi
            wal -i "$wp" -n -q
            [[ -f "$HOME/.local/scripts/hypr/update-hypr-colors.sh" ]] && "$HOME/.local/scripts/hypr/update-hypr-colors.sh"
        fi
        notify_action "Applied Theme: $theme_choice"
        exit 0
    fi
}

apply_wallpaper() {
    notify_action "Selecting Wallpaper..."
    wall_choice=$(printf '%s\n' "${wallpapers[@]}" | walker --dmenu -p "Choose Wallpaper")
    if [[ -n "$wall_choice" ]]; then
        wall_path="$WALLPAPERS_DIR/$wall_choice"
        if [[ -f "$wall_path" ]]; then
            swww img "$wall_path" --transition-fps 60 --transition-type=random --transition-duration=3
            wal -i "$wall_path" -n -q
            [[ -f "$HOME/.local/scripts/hypr/update-hypr-colors.sh" ]] && "$HOME/.local/scripts/hypr/update-hypr-colors.sh"
            notify_action "Applied Wallpaper: $wall_choice"
            exit 0
        fi
    fi
}

install_font() {
    notify_action "Opening Omarchy Font Manager..."
    bash ~/.local/scripts/waks_manager/omarchy-font.sh
}

# ----------------------------
# Main Menu Loop
# ----------------------------
while true; do
    choice=$(printf '%s\n' "${options[@]}" | walker --dmenu -p "Omarchy: STYLE")
    case "$choice" in
        "Themes") apply_theme ;;
        "Wallpapers") apply_wallpaper ;;
        "Fonts") install_font ;;
        "Back") bash ~/.local/scripts/waks_manager/menu-main.sh; exit 0 ;;
        *) exit 0 ;;
    esac
done
