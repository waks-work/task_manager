#!/usr/bin/env bash
# =========================================================
# Omarchy Learn Menu - Qutebrowser Integration
# =========================================================
set -euo pipefail
IFS=$'\n\t'

# ----------------------------
# Config / Paths
# ----------------------------
DATA_DIR="$HOME/.local/share/omarchy"
ICON_DIR="$DATA_DIR/icons"
LOG_FILE="$DATA_DIR/actions.log"
QT_BROWSER="$HOME/.local/scripts/waks_manager/qt-browser.sh"

mkdir -p "$DATA_DIR" "$ICON_DIR"
touch "$LOG_FILE"

# ----------------------------
# Utilities
# ----------------------------
notify_action() {
  local msg="$1"
  notify-send "Omarchy" "$msg"
  printf '%s %s\n' "$(date '+%F %T')" "$msg" >> "$LOG_FILE"
}

prompt_choice() {
  local choices="$1"
  local prompt="$2"
  if command -v walker >/dev/null 2>&1; then
    printf '%s\n' "$choices" | walker --dmenu -p "$prompt"
  elif command -v gum >/dev/null 2>&1; then
    printf '%s\n' "$choices" | gum choose --header "$prompt" --no-limit
  else
    echo "$choices"
    read -r -p "$prompt " REPLY
    echo "$REPLY"
  fi
}

slugify() {
  local s="$*"
  s="$(printf '%s' "$s" | tr '[:upper:]' '[:lower:]' | sed -E 's#[ /]+#-#g; s#[^a-z0-9-]##g; s#-+#-#g; s#(^-|-$)##g')"
  printf '%s' "$s"
}

# ----------------------------
# Learn Resources (name => URL)
# ----------------------------
declare -A LEARN_RESOURCES=(
  ["Neovim"]="https://neovim.io/doc/user/"
  ["Bash"]="https://www.gnu.org/software/bash/manual/bash.html"
  ["Hyprland"]="https://wiki.hyprland.org/"
  ["Arch Linux"]="https://wiki.archlinux.org/"
  ["Omarchy Docs"]="$HOME/.local/share/omarchy/docs/index.html"
)

# ----------------------------
# Hyprland Helpers
# ----------------------------
wait_for_window_by_class() {
  local class="$1"
  local tries="${2:-40}"
  local wid=""
  while (( tries > 0 )); do
    wid=$(hyprctl clients -j 2>/dev/null | jq -r --arg cls "$class" '.[] | select(.class == $cls) | .address' | head -n1 || true)
    if [[ -n "$wid" ]]; then
      printf '%s' "$wid"
      return 0
    fi
    sleep 0.25
    ((tries--))
  done
  return 1
}

place_window_fill_with_padding() {
    local wid="$1"          
    local padding="${2:-36}"      
    local workspace="${3:-}"    
    local float="${4:-0}"        

    sleep 0.3

    local mon_height
    mon_height=$(hyprctl monitors -j 2>/dev/null | jq -r '.[0].height // 1080' 2>/dev/null || echo 1080)

    if [[ "$float" -eq 1 ]]; then
        hyprctl dispatch togglefloating "address:$wid" 2>/dev/null || true
        sleep 0.1
        hyprctl dispatch centerwindow "address:$wid" 2>/dev/null || true
    else
        hyprctl dispatch toggletiled "address:$wid" 2>/dev/null || true
        sleep 0.1

        if [[ -n "$workspace" && "$workspace" =~ ^[0-9]+$ ]]; then
            hyprctl dispatch movetoworkspace "$workspace,address:$wid" 2>/dev/null || true
        fi

        sleep 0.15
        local target_h=$((mon_height - padding))
        hyprctl dispatch resizewindowpixel exact "address:$wid" "100%,$target_h" 2>/dev/null || true
        hyprctl dispatch moveintogroup "address:$wid" 2>/dev/null || true
    fi

    (sleep 0.6 && hyprctl dispatch focuswindow "address:$wid" 2>/dev/null) & disown
}

# ----------------------------
# Launch Learn Web App (Qutebrowser - Pure App Mode)
# ----------------------------
launch_webapp_core() {
  local url="$1"
  local app_class="$2"
  local app_title="$3"

  echo "🚀 Launching: $app_title ($url)"

  # Launch in app mode with minimal UI
  "$QT_BROWSER" -a "$url" >/dev/null 2>&1 &

  # Wait for window by class (more reliable than title)
  sleep 1.0
  local wid
  wid=$(wait_for_window_by_class "$app_class" 30)
  if [[ -z "$wid" ]]; then
    notify_action "❌ Launch aborted: no Qutebrowser window found for class: $app_class"
    return 1
  fi

  # Place window properly
  place_window_fill_with_padding "$wid" 36 "" 0
  notify_action "✅ Launched: $app_title"
}

# ----------------------------
# Close Learn Web App
# ----------------------------
close_learn_webapp() {
  local options=()
  declare -A MAP_WID
  for name in "${!LEARN_RESOURCES[@]}"; do
    slug=$(slugify "$name")
    app_class="omarchy-learn-${slug}"
    wid=$(hyprctl clients -j 2>/dev/null | jq -r --arg cls "$app_class" '.[] | select(.class==$cls) | .address' || true)
    [[ -n "$wid" ]] && { options+=("$name"); MAP_WID["$name"]="$wid"; }
  done

  [[ ${#options[@]} -eq 0 ]] && { notify_action "No running Learn web apps"; return; }

  local pick
  pick=$(printf '%s\n' "${options[@]}" | walker --dmenu -p "Close Learn Web App")
  [[ -z "$pick" ]] && return

  hyprctl dispatch closewindow "address:${MAP_WID[$pick]}" 2>/dev/null && notify_action "Closed: $pick"
}

# ----------------------------
# Main Menu
# ----------------------------
main_learn_menu() {
  local options=("${!LEARN_RESOURCES[@]}" "Close Web App" "Back")
  local choice
  choice=$(printf '%s\n' "${options[@]}" | walker --dmenu -p "Omarchy: Learn")

  case "$choice" in
    "Back") 
      if [[ -x "$HOME/.local/scripts/waks_manager/menu-main.sh" ]]; then
        bash "$HOME/.local/scripts/waks_manager/menu-main.sh"
      fi
      exit 0 
      ;;
    "Close Web App") close_learn_webapp; exit 0 ;;
    *)
      local url="${LEARN_RESOURCES[$choice]}"
      slug=$(slugify "$choice")
      app_class="omarchy-learn-${slug}"
      app_title="$choice"
      launch_webapp_core "$url" "$app_class" "$app_title"
      ;;
  esac
}

# ----------------------------
# Entrypoint
# ----------------------------
main_learn_menu
