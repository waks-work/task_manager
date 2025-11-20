#!/usr/bin/env bash
# =========================================================
# Omarchy Apps Menu - Fully Dynamic (All-in-One) - Final
# - Uses your working hyprctl logic for window placement
# - Tiling-first, but supports floating per-app
# - Persistent webapps stored in ~/.local/share/omarchy/webapps.tsv
# =========================================================
set -euo pipefail
IFS=$'\n\t'

# ----------------------------
# Config / Paths
# ----------------------------
DATA_DIR="$HOME/.local/share/omarchy"
WEBAPPS_FILE="$DATA_DIR/webapps.tsv"   # name<TAB>url<TAB>icon<TAB>profile<TAB>workspace
ICON_DIR="$DATA_DIR/icons"
HYPR_CONF="$HOME/.config/hypr/hyprland.conf"
BROWSER_CMD="$HOME/.local/scripts/waks_manager/qt-browser.sh"                     # change to chromium/google-chrome if desired

mkdir -p "$DATA_DIR" "$ICON_DIR"

LOG_FILE="$DATA_DIR/actions.log"
touch "$LOG_FILE"

# ----------------------------
# Utilities
# ----------------------------
notify_action() {
  local msg="$1"
  notify-send "Omarchy" "$msg"
  printf '%s %s\n' "$(date '+%F %T')" "$msg" >> "$LOG_FILE"
}

# =========================================================
# Omarchy Floating Terminal Launcher (Hyprland-Ready)
# =========================================================

# ----------------------------
# Launch floating terminal (interactive, runs main menu inside)
# ----------------------------
launch_floating_terminal() {
    local WINDOW_TITLE="Omarchy Terminal"
    local SCRIPT="$1"

    # Ensure persistent Hyprland float rule
    if [[ -f "$HYPR_CONF" ]] && ! grep -Fq "windowrulev2 = float, title:^$WINDOW_TITLE$" "$HYPR_CONF"; then
        echo -e "\n# Omarchy Terminal float rule\nwindowrulev2 = float, title:^$WINDOW_TITLE$" >> "$HYPR_CONF"
    fi

    # Launch floating terminal running the provided script
    wezterm start -- bash --login -i -c "
        printf '\033]2;%s\033\\' \"$WINDOW_TITLE\"
        source \"$SCRIPT\"
        main_menu
        exec bash --login -i
    " &

    # Wait for the terminal window to appear and focus it
    local timeout=0 wid=""
    while [[ $timeout -lt 40 ]]; do
        wid=$(hyprctl clients -j 2>/dev/null | jq -r --arg title "$WINDOW_TITLE" '.[] | select(.title==$title) | .address' | head -n1)
        [[ -n "$wid" ]] && break
        sleep 0.05
        ((timeout++))
    done

    [[ -n "$wid" ]] && hyprctl dispatch focuswindow "address:$wid"
}

# ----------------------------
# Use same functions but run in floating terminal
# ----------------------------
prompt_input() {
    local prompt="$1"
    local placeholder="${2:-}"

    if command -v gum >/dev/null 2>&1; then
        gum input --prompt "$prompt" --placeholder "$placeholder"
    else
        read -r -p "$prompt " REPLY
        printf '%s' "$REPLY"
    fi
}

prompt_choice() {
    local choices="$1"
    local prompt="$2"

    if command -v gum >/dev/null 2>&1; then
        printf '%s\n' "$choices" | gum choose --header "$prompt" --no-limit
    else
        printf '%s\n' "$choices"
        read -r -p "$prompt " REPLY
        printf '%s' "$REPLY"
    fi
}

# slugify helper for class names
slugify() {
  local s="$*"
  # lowercase, replace spaces + slashes with -, keep alnum and -
  s="$(printf '%s' "$s" | tr '[:upper:]' '[:lower:]' | sed -E 's#[ /]+#-#g; s#[^a-z0-9-]##g; s#-+#-#g; s#(^-|-$)##g')"
  printf '%s' "$s"
}

# ----------------------------
# App lists (quick presets)
# ----------------------------
TERMINAL_APPS=("wezterm" "alacritty" "kitty" "gnome-terminal")
BROWSER_APPS=("~/.local/scripts/waks_manager/qt-browser.sh" "firefox" "chromium")
EDITOR_APPS=("nvim" "code" "gedit")
FILE_APPS=("thunar" "nautilus" "pcmanfm")
CREATIVE_APPS=("gimp" "krita" "inkscape" "blender")
TUI_APPS=("htop" "ncdu" "ranger")

# ----------------------------
# Webapps: load/save
# ----------------------------
load_webapps() {
  WEBAPPS=()
  if [[ -f "$WEBAPPS_FILE" ]]; then
    while IFS=$'\t' read -r name url icon profile workspace; do
      [[ -z "$name" ]] && continue
      WEBAPPS+=("$name|$url|$icon|$profile|$workspace")
    done < "$WEBAPPS_FILE"
  fi
}

save_webapps() {
  : > "$WEBAPPS_FILE"
  for entry in "${WEBAPPS[@]:-}"; do
    IFS='|' read -r name url icon profile workspace <<< "$entry"
    printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$url" "$icon" "$profile" "$workspace" >> "$WEBAPPS_FILE"
  done
}

# ----------------------------
# Hyprland helpers (minimal, safe modifications)
# ----------------------------
ensure_minimal_hypr_rules() {
  # Ensure a minimal Qutebrowser float rule exists so Qutebrowser windows are recognized.
  if [[ -f "$HYPR_CONF" ]]; then
    if ! grep -Fq "windowrulev2 = float, class:Qutebrowser" "$HYPR_CONF"; then
      printf "\n# --- Omarchy: ensure Qutebrowser web apps float by default ---\nwindowrulev2 = float, class:Qutebrowser\n" >> "$HYPR_CONF"
      notify_action "Appended minimal Qutebrowser float rule to hyprland.conf"
    fi
  else
    notify_action "Warning: hyprland.conf not found at $HYPR_CONF — skipping auto-rule"
  fi
}

add_hypr_rule_for_app() {
  local app_name="$1"
  local workspace="${2:-2}"
  if [[ -f "$HYPR_CONF" ]]; then
    # create a stable rule that targets the title (safer than relying on class)
    local rule="windowrulev2 = float, title:^${app_name//\//\\/}\$, workspace:$workspace"
    if ! grep -Fq "$rule" "$HYPR_CONF"; then
      # append under section marker if present, else append
      if grep -Fq "Web Apps" "$HYPR_CONF"; then
        sed -i "/Web Apps/ a $rule" "$HYPR_CONF"
      else
        echo -e "\n# --- Omarchy web app rule for $app_name ---\n$rule" >> "$HYPR_CONF"
      fi
      notify_action "Added Hyprland rule for $app_name (workspace $workspace)"
    fi
  fi
}

remove_hypr_rule_for_app() {
  local app_name="$1"
  if [[ -f "$HYPR_CONF" ]]; then
    # remove rules referencing the title exactly
    sed -i "/title:\\^${app_name//\//\\/}\\\$/d" "$HYPR_CONF" || true
    notify_action "Removed Hyprland rule for $app_name"
  fi
}

# ----------------------------
# Helpers: detect window and monitor size
# ----------------------------
wait_for_window_by_title() {
  local title="$1"
  local tries="${2:-40}"
  local wid=""
  while (( tries > 0 )); do
    # hyprctl clients -> lines containing the title; print the first field (id)
    wid=$(hyprctl clients 2>/dev/null | awk -v t="$title" 'BEGIN{IGNORECASE=1} index($0,t){print $1; exit}')
    if [[ -n "$wid" ]]; then
      printf '%s' "$wid"
      return 0
    fi
    sleep 0.25
    ((tries--))
  done
  return 1
}

get_primary_monitor_size() {
  hyprctl monitors 2>/dev/null | awk '/active/ { split($3,a,"x"); print a[1], a[2]; exit }'
}

# ----------------------------
# Placement: focus -> move workspace -> tile/float -> resize & move
# (This avoids "Invalid dispatcher" errors by operating on focused window)
# ----------------------------

# =========================================================
# PLACE WINDOW — FULL TILE + CORRECT WORKSPACE + QUIET FOCUS
# =========================================================
place_window_fill_with_padding() {
    local wid="$1"          # window ID (address form or numeric)
    local padding="${2:-36}"      # top padding (e.g., for waybar)
    local workspace="${3:-}"    # target workspace
    local float="${4:-0}"        # 0 = tile, 1 = float

    # Give Hyprland time to register window before manipulation
    sleep 0.3

    # Get monitor height safely (fallback to 1080 if jq/hyprctl fail)
    local mon_height
    mon_height=$(hyprctl monitors -j 2>/dev/null | jq -r '.[0].height // 1080' 2>/dev/null || echo 1080)

    if [[ "$float" -eq 1 ]]; then
        # Floating window placement (centered) - use address: form to be robust
        hyprctl dispatch togglefloating "address:$wid" 2>/dev/null || true
        sleep 0.1
        hyprctl dispatch centerwindow "address:$wid" 2>/dev/null || true
    else
        # Ensure it's tiled and fills full height (minus top padding)
        # toggletiled uses address: style for many hyprctl builds
        hyprctl dispatch toggletiled "address:$wid" 2>/dev/null || true
        sleep 0.1

        # Move the window to target workspace WITHOUT focusing user away:
        if [[ -n "$workspace" && "$workspace" =~ ^[0-9]+$ ]]; then
            hyprctl dispatch movetoworkspace "$workspace,address:$wid" 2>/dev/null || true
        fi

        sleep 0.15
        # resizewindowpixel exact expects pixel values; calculate height minus padding
        local target_h=$((mon_height - padding))
        hyprctl dispatch resizewindowpixel exact "address:$wid" "100%,$target_h" 2>/dev/null || true
        # try to put it in the tiling group so it behaves like a normal tiled window
        hyprctl dispatch moveintogroup "address:$wid" 2>/dev/null || true
    fi

    # Delay focus so it doesn’t steal from current window
    (sleep 0.6 && hyprctl dispatch focuswindow "address:$wid" 2>/dev/null) & disown
}

# =========================================================
# CORE LAUNCHER — WEBAPP HANDLER (CURRENT WORKSPACE SAFE)
# =========================================================
launch_webapp_core() {
    local app_url="$1"
    local app_class="$2"
    local app_title="$3"
    local app_icon="${4:-}"
    local float_mode="${5:-0}"   # 0 = tile, 1 = float
    local workspace="${6:-}"     # optional

    # Determine current workspace if not specified
    local current_ws
    current_ws=$(hyprctl activeworkspace -j 2>/dev/null | jq -r '.id // empty' 2>/dev/null || echo "")
    local target_ws="${workspace:-$current_ws}"

    # Check if an instance already exists (match class)
    local existing_wid
    existing_wid=$(hyprctl clients -j 2>/dev/null | jq -r --arg cls "$app_class" '.[] | select(.class == $cls) | .address' | head -n1 || true)

    if [[ -n "$existing_wid" ]]; then
        echo "[Omarchy] Focusing existing instance of $app_class"
        hyprctl dispatch focuswindow "address:$existing_wid" 2>/dev/null || true
        hyprctl dispatch movetoworkspace "$target_ws,address:$existing_wid" 2>/dev/null || true
        return 0
    fi

    echo "[Omarchy] Launching new instance of $app_class on workspace ${target_ws:-current}"

    # ------------------------------------------------------------
    # 🚀 Launch isolated Qutebrowser app instance with per-app profile
    # ------------------------------------------------------------
    local app_profile_dir="$HOME/.config/qutebrowser/app-profiles/${app_class}"
    mkdir -p "$app_profile_dir"

    # Create qutebrowser config for this app - COMPLETELY MINIMAL UI
    cat > "$app_profile_dir/config.py" << EOF
config.load_autoconfig(False)

# =========================================================
# PURE APP MODE - NO UI ELEMENTS
# =========================================================

# Window settings - completely clean
c.window.title_format = "$app_title"
c.window.hide_decoration = True  # Remove window decorations

# Completely hide ALL UI elements
c.tabs.show = 'never'
c.statusbar.show = 'never'
c.scrolling.bar = 'never'

# Remove all padding and margins
c.tabs.padding = {'bottom': 0, 'left': 0, 'right': 0, 'top': 0}
c.statusbar.padding = {'bottom': 0, 'left': 0, 'right': 0, 'top': 0}
c.messages.timeout = 0  # Hide messages instantly

# Disable all completion and hints UI
c.completion.open_categories = []
c.completion.show = 'never'
c.hints.leave_on_load = True

# Force dark mode for all sites
c.colors.webpage.darkmode.enabled = True
c.colors.webpage.preferred_color_scheme = 'dark'
c.colors.webpage.bg = 'black'

# Smooth scrolling for app-like feel
c.scrolling.smooth = True

# Single site focus for app mode
c.url.start_pages = ['$app_url']
c.url.default_page = '$app_url'

# Auto-close when last tab closes (app-like behavior)
c.tabs.last_close = 'close'

# User agent for compatibility
c.content.headers.user_agent = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Safari/537.36'

# Disable all prompts and confirmations
c.content.notifications.enabled = False
c.content.register_protocol_handler = False
c.content.geolocation = False

# Hide download bar
c.downloads.remove_finished = 1000

print("🔮 Pure App Mode: $app_title - $app_url")
EOF

    # Launch qutebrowser with app-specific config
    # Use --target window and let config handle the minimal UI
    "$BROWSER_CMD" \
        --basedir "$app_profile_dir" \
        --target window \
        "$app_url" \
        >/dev/null 2>&1 &

    # Wait for new window to appear (timeout ~6s)
    local timeout=0 new_wid=""
    while [[ $timeout -lt 30 ]]; do
        new_wid=$(hyprctl clients -j 2>/dev/null | jq -r --arg cls "$app_class" '.[] | select(.class == $cls) | .address' | head -n 1 || true)
        [[ -n "$new_wid" ]] && break
        sleep 0.25
        ((timeout++))
    done

    # Add short grace delay to allow window to be fully mapped
    sleep 0.8

    if [[ -z "$new_wid" ]]; then
        echo "[Omarchy] ❌ Launch aborted: could not detect window."
        return 1
    fi

    echo "[Omarchy] ✅ Window detected: $new_wid → placing..."
    place_window_fill_with_padding "$new_wid" 36 "$target_ws" "$float_mode"
    return 0
}

# ----------------------------
# Add / Remove / Launch wrappers
# ----------------------------
add_webapp() {
  local app_name app_url icon_ref profile workspace

  app_name=$(prompt_input "Web App Name>" "My Web App")
  [[ -z "$app_name" ]] && { notify_action "Aborted: no name"; return 1; }

  app_url=$(prompt_input "URL>" "https://example.com")
  [[ -z "$app_url" ]] && { notify_action "Aborted: no URL"; return 1; }

  icon_ref=$(prompt_input "Icon URL or local path (optional)>" "")
  profile=$(prompt_input "Profile name? (optional, blank = shared)>" "")
  workspace=$(prompt_input "Workspace number (optional, default 2)>" "2")
  [[ -z "$workspace" ]] && workspace=2

  # download icon if URL
  local icon_path=""
  if [[ -n "$icon_ref" ]]; then
    if [[ "$icon_ref" =~ ^https?:// ]]; then
      icon_path="$ICON_DIR/${app_name// /_}.png"
      if command -v curl >/dev/null 2>&1; then
        curl -sL -o "$icon_path" "$icon_ref" || { notify_action "Failed to download icon, using none."; icon_path=""; }
      else
        notify_action "curl missing; cannot download icon. Skipping icon."
        icon_path=""
      fi
    else
      # treat as local path
      if [[ -f "$icon_ref" ]]; then
        cp "$icon_ref" "$ICON_DIR/${app_name// /_}.$(basename "$icon_ref")"
        icon_path="$ICON_DIR/${app_name// /_}.$(basename "$icon_ref")"
      else
        notify_action "Icon path not found; skipping icon."
        icon_path=""
      fi
    fi
  fi

  # create .desktop app in local applications so walker/rofi can find it
  local desktop_dir="$HOME/.local/share/applications"
  mkdir -p "$desktop_dir"
  local desktop_file="$desktop_dir/$app_name.desktop"

  # Generate slug for app class
  local slug
  slug=$(slugify "$app_name")
  local app_class="omarchy-${slug}"

  cat > "$desktop_file" <<EOF
[Desktop Entry]
Version=1.0
Name=$app_name
Comment=$app_name
Exec=$HOME/.local/scripts/waks_manager/qt-browser.sh -a "$app_url"
Terminal=false
Type=Application
Icon=$icon_path
StartupNotify=true
StartupWMClass=$app_class
EOF

  # Write to persistent file
  load_webapps
  WEBAPPS+=("$app_name|$app_url|$icon_path|$profile|$workspace")
  save_webapps

  # ensure minimal hypr rule + add app-specific rule
  ensure_minimal_hypr_rules
  add_hypr_rule_for_app "$app_name" "$workspace"

  notify_action "Added web app: $app_name"
}

remove_webapp() {
  load_webapps
  if [[ ${#WEBAPPS[@]} -eq 0 ]]; then
    notify_action "No web apps to remove"
    return 0
  fi

  local names=()
  for e in "${WEBAPPS[@]}"; do IFS='|' read -r n _ <<< "$e"; names+=("$n"); done

  local pick
  pick=$(printf '%s\n' "${names[@]}" | prompt_choice "$(printf '%s\n' "${names[@]}")" "Choose web app to remove")
  [[ -z "$pick" ]] && { notify_action "Remove aborted"; return 1; }

  # find and remove entry
  local newlist=()
  for e in "${WEBAPPS[@]}"; do IFS='|' read -r n u i p w <<< "$e"; if [[ "$n" == "$pick" ]]; then
      [[ -f "$HOME/.local/share/applications/$n.desktop" ]] && rm -f "$HOME/.local/share/applications/$n.desktop"
      [[ -n "$i" && -f "$i" ]] && rm -f "$i"
      remove_hypr_rule_for_app "$n"
      notify_action "Removed web app: $n"
    else
      newlist+=("$e")
    fi; done
  WEBAPPS=("${newlist[@]}")
  save_webapps
}

launch_webapp() {
  load_webapps
  if [[ ${#WEBAPPS[@]} -eq 0 ]]; then
    notify_action "No web apps defined yet"
    return 0
  fi

  local names=()
  declare -A MAP_URL
  declare -A MAP_PROFILE
  declare -A MAP_ICON
  declare -A MAP_WS
  for e in "${WEBAPPS[@]}"; do IFS='|' read -r n u i p w <<< "$e"; names+=("$n"); MAP_URL["$n"]="$u"; MAP_PROFILE["$n"]="$p"; MAP_ICON["$n"]="$i"; MAP_WS["$n"]="$w"; done

  local pick
  if command -v walker >/dev/null 2>&1; then
    pick=$(printf '%s\n' "${names[@]}" | walker --dmenu -p "Select Web App to Launch")
  else
    pick=$(printf '%s\n' "${names[@]}" | prompt_choice "$(printf '%s\n' "${names[@]}")" "Select Web App to Launch")
  fi
  
  [[ -z "$pick" ]] && { notify_action "Launch aborted"; return 1; }

  local url="${MAP_URL[$pick]}"
  local profile="${MAP_PROFILE[$pick]}"
  local icon="${MAP_ICON[$pick]}"
  local workspace="${MAP_WS[$pick]:-}"

  # build class name from pick (omarchy-<slug>)
  local slug
  slug=$(slugify "$pick")
  local app_class="omarchy-${slug}"
  local app_title="omarchy-${slug}"

  notify_action "Launching web app: $pick (class: $app_class)"
  # prefer tiled windows (0) so Hyprland tiling works well; change last arg to 1 to float
  launch_webapp_core "$url" "$app_class" "$app_title" "$icon" 0 "$workspace" || notify_action "Launch might have failed for $pick"
}

# ----------------------------
# Launch submenu in floating terminal if not already inside
# ----------------------------
launch_submenu() {
    local script_path="$1"
    local menu_func="$2"
    local submenu_name="$3"
    shift 3

    # Not inside floating terminal → spawn new terminal asynchronously
    if [[ -z "${OMARCHY_INSIDE_FLOAT:-}" ]]; then
        export OMARCHY_INSIDE_FLOAT=1

        wezterm start --always-new-process -- bash -ic "
            printf '\033]2;%s\033\\' 'omarchy-terminal'
            source \"$script_path\"
            $menu_func
            # Terminal will exit automatically after the function finishes
        " >/dev/null 2>&1 &

        # Give terminal time to spawn
        sleep 0.8

        # Stop parent menu from continuing
        return 1
    fi

    # Already inside floating terminal → normal submenu
    while true; do
        local action
        action=$(printf '%s\n' "$@" | walker --dmenu -p "$submenu_name")
        case "$action" in
            "Launch") launch_webapp ;;
            "Add") add_webapp ;;
            "Remove") remove_webapp ;;
            "Back") break ;;
            *) break ;;
        esac
    done
}

# ----------------------------
# Main menu loop
# ----------------------------
main_menu() {
  local options=("Terminal" "Browser" "Editor" "Files" "Creative" "TUI" "Web" "Back")
  while true; do
    local choice
    choice=$(printf '%s\n' "${options[@]}" | walker --dmenu -p "Omarchy: Apps")
    [[ -z "$choice" ]] && exit 0

    case "$choice" in
      "Terminal")
        local app; app=$(printf '%s\n' "${TERMINAL_APPS[@]}" | walker --dmenu -p "Terminal Apps")
        [[ -n "$app" ]] && notify_action "Launching $app" && $app & ;;
      "Browser")
        local app; app=$(printf '%s\n' "${BROWSER_APPS[@]}" | walker --dmenu -p "Browser Apps")
        [[ -n "$app" ]] && notify_action "Launching $app" && $app & ;;
      "Editor")
        local app; app=$(printf '%s\n' "${EDITOR_APPS[@]}" | walker --dmenu -p "Editors")
        [[ -n "$app" ]] && notify_action "Launching $app" && $app & ;;
      "Files")
        local app; app=$(printf '%s\n' "${FILE_APPS[@]}" | walker --dmenu -p "File Managers")
        [[ -n "$app" ]] && notify_action "Launching $app" && $app & ;;
      "Creative")
        local app; app=$(printf '%s\n' "${CREATIVE_APPS[@]}" | walker --dmenu -p "Creative Tools")
        [[ -n "$app" ]] && notify_action "Launching $app" && $app & ;;
      "TUI")
        local app; app=$(printf '%s\n' "${TUI_APPS[@]}" | walker --dmenu -p "TUI Apps")
        [[ -n "$app" ]] && notify_action "Launching $app" && $app & ;;
      "Web")
          launch_submenu "$HOME/.local/scripts/waks_manager/menu-apps.sh" "main_menu" "Web Apps Menu" "Launch" "Add" "Remove" "Back" || continue
          ;;
      "Back")
        if [[ -x "$HOME/.local/scripts/waks_manager/menu-main.sh" ]]; then
          bash "$HOME/.local/scripts/waks_manager/menu-main.sh"
        fi
        exit 0
        ;;
      *) exit 0 ;;
    esac
  done
}

# ----------------------------
# Entrypoint
# ----------------------------
ensure_minimal_hypr_rules
load_webapps
main_menu
