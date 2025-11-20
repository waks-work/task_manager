#!/usr/bin/env bash
CONFIG="$HOME/.config/walker/omarchy.json"

# Top-level categories from JSON keys
choices=$(jq -r '.Omarchy | to_entries[] | .key' "$CONFIG" | awk '{printf "%-12s\n",$0}') 

selection=$(echo "$choices" | walker --dmenu -p "Omarchy Menu" --width 120)

if [[ -n "$selection" ]]; then
    case "$selection" in
        "Apps")
            # Only Apps opens the floating terminal
            bash "$HOME/.local/scripts/waks_manager/menu-apps.sh"
            ;;
        *)
            # Run command directly from JSON, no terminal needed
            cmd=$(jq -r --arg choice "$selection" '.Omarchy[$choice]' "$CONFIG")
            [[ -n "$cmd" ]] && eval "$cmd"
            ;;
    esac
fi
