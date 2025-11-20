#!/usr/bin/env bash
# =========================================================
# Omarchy Capture Menu - Full Refactor
# =========================================================

notify_action() {
    local msg="$1"
    notify-send "Omarchy Capture" "$msg"
    mkdir -p "$HOME/.local/share/omarchy"
    echo "$(date +'%Y-%m-%d %H:%M:%S') - $msg" >> "$HOME/.local/share/omarchy/history.log"
}

# ----------------------------
# Functions
# ----------------------------

full_screenshot() {
    file=~/Pictures/Screenshots/$(date +'%Y-%m-%d_%H-%M-%S').png
    grim "$file"
    notify_action "Screenshot saved: $file"

    # Ask for auto-edit
    edit=$(echo -e "Yes\nNo" | walker --dmenu -p "Auto-edit screenshot?")
    [[ "$edit" == "Yes" ]] && image_edit "$file"
}

select_area() {
    file=~/Pictures/Screenshots/$(date +'%Y-%m-%d_%H-%M-%S').png
    slurp | grim -g - "$file"
    notify_action "Screenshot saved: $file"

    # Auto-edit option
    edit=$(echo -e "Yes\nNo" | walker --dmenu -p "Auto-edit screenshot?")
    [[ "$edit" == "Yes" ]] && image_edit "$file"
}

active_window() {
    geom=$(hyprctl activewindow -j | jq -r '.at | "\(.[0]),\(.[1]) \(.[2])x\(.[3])"')
    file=~/Pictures/Screenshots/window_$(date +'%Y-%m-%d_%H-%M-%S').png
    grim -g "$geom" "$file"
    notify_action "Screenshot saved: $file"

    edit=$(echo -e "Yes\nNo" | walker --dmenu -p "Auto-edit screenshot?")
    [[ "$edit" == "Yes" ]] && image_edit "$file"
}

record_screen() {
    file=~/Videos/record_$(date +'%Y-%m-%d_%H-%M-%S').mp4
    recorder=$(echo -e "wf-recorder\nOBS Studio\nCancel" | walker --dmenu -p "Select Recorder:")
    case "$recorder" in
        "wf-recorder")
            wf-recorder -f "$file"
            notify_action "Screen recording saved: $file"
            ;;
        "OBS Studio")
            obs &
            notify_action "OBS Studio launched for recording"
            ;;
        "Cancel"|"" ) ;;
    esac
}

image_edit() {
    # If argument is passed, edit that file; else select new image
    if [[ -n "$1" ]]; then
        file_to_edit="$1"
    else
        file_to_edit=$(zenity --file-selection --title="Select Image to Edit" \
            --file-filter="Images | *.png *.jpg *.jpeg *.bmp *.gif")
        [ -z "$file_to_edit" ] && return
    fi

    editor=$(echo -e "GIMP\nKrita\nImageMagick Convert\nCancel" | walker --dmenu -p "Choose Editor for $file_to_edit:")
    case "$editor" in
        "GIMP") gimp "$file_to_edit" & ;;
        "Krita") krita "$file_to_edit" & ;;
        "ImageMagick Convert")
            wezterm -e bash -c "convert '$file_to_edit' '${file_to_edit%.*}_converted.png'"
            notify_action "Image converted: ${file_to_edit%.*}_converted.png"
            ;;
        "Cancel"|"" ) ;;
    esac
}

# ----------------------------
# Main Menu
# ----------------------------

options="Full Screenshot\nSelect Area\nActive Window\nRecord Screen\nImage Editing\nBack"
choice=$(echo -e "$options" | walker --dmenu -p "Omarchy: Capture")

case "$choice" in
    "Full Screenshot") full_screenshot ;;
    "Select Area") select_area ;;
    "Active Window") active_window ;;
    "Record Screen") record_screen ;;
    "Image Editing") image_edit ;;
    "Back") bash ~/.local/scripts/waks_manager/menu-main.sh ;;
    *) exit 0 ;;
esac
