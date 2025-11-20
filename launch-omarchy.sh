#!/usr/bin/env bash
# Omarchy Launcher with Quick Status Dashboard (Phase 4+)

CONFIG=~/.config/walker/omarchy.json
HISTORY=~/.local/share/omarchy/history.log

notify_action() {
    local msg="$1"
    notify-send "Omarchy" "$msg"
    echo "$(date +'%Y-%m-%d %H:%M:%S') - $msg" >> "$HISTORY"
}

while true; do
    # Dynamic status info
    BAT=$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null || echo "N/A")
    WIFI=$(nmcli -t -f ACTIVE,SSID dev wifi | awk -F: '$1=="yes"{print $2}' || echo "Disconnected")
    UPDATES=$(checkupdates 2>/dev/null | wc -l || echo 0)
    MEM=$(free -h | awk '/Mem:/ {print $3 "/" $2}')
    UPTIME=$(uptime -p | sed 's/up //')
    
    prompt="Omarchy | Battery: $BAT% | Wi-Fi: $WIFI | Updates: $UPDATES | RAM: $MEM | Uptime: $UPTIME"
    
    choice=$(jq -r '.Omarchy | to_entries[] | .key' "$CONFIG" \
        | walker --dmenu -p "$prompt")
    
    if [[ -n "$choice" ]]; then
        cmd=$(jq -r --arg choice "$choice" '.Omarchy[$choice]' "$CONFIG")
        eval "$cmd"
    else
        break
    fi
done
