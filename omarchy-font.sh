#!/usr/bin/env bash
# =========================================================
# Omarchy Font Manager – Download, Apply, and Manage Fonts (Walker DMenu)
# =========================================================

set -e
shopt -s nullglob

OMARCHY_DIR="$HOME/.config/walker/omarchy/fonts"
CACHE_DIR="$HOME/.cache/omarchy"
CACHE_FILE="$CACHE_DIR/fonts.list"
mkdir -p "$OMARCHY_DIR" "$CACHE_DIR"

# =========================================================
# 🧠 FONT CACHE SYSTEM
# =========================================================

refresh_fonts_cache() {
    {
        declare -A fonts_map

        # Local fonts
        for f in "$OMARCHY_DIR"/*.{ttf,otf}; do
            [[ -f "$f" ]] || continue
            family=$(fc-scan --format='%{family}\n' "$f" | head -n1)
            [[ -n "$family" ]] || continue
            fonts_map["$family"]="$f"
        done

        # System fonts
        while read -r fam; do
            [[ -z "$fam" ]] && continue
            font_path=$(fc-match -f '%{file}\n' "$fam" | head -n1)
            [[ -n "$font_path" && -f "$font_path" ]] || continue
            fonts_map["$fam"]="$font_path"
        done < <(fc-list : family | sed 's/, /\n/g' | sort -u)

        # Write fonts to cache
        for key in "${!fonts_map[@]}"; do
            echo "$key"
        done | sort > "$CACHE_FILE"
    } &
}

DEBUG_LOG="$HOME/.local/share/omarchy/font-debug.log"
log_debug() {
    echo "[DEBUG] $*" >> "$DEBUG_LOG"
}

# =========================================================
# 📊 PROGRESS GUI LOADER (Concurrent Zenity)
# =========================================================
show_loading_gui() {
    log_debug "Launching zenity progress GUI (concurrent)..."
    log_debug "DISPLAY=$DISPLAY"
    log_debug "DBUS_SESSION_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS"

    (
        tail -f /dev/null | zenity --progress \
            --title="🎨 Omarchy Fonts" \
            --text="<span weight='bold'>⏳ Building Font Cache...</span>\nIndexing system fonts for optimal performance." \
            --pulsate \
            --auto-close \
            --no-cancel \
            --width=400 \
            --height=120 \
            --no-markup
    ) >"$HOME/.local/share/omarchy/font-zenity.log" 2>&1 &
    
    local pid=$!
    log_debug "Zenity launched with PID $pid (logs in font-zenity.log)"
    echo "$pid"
}

# =========================================================
# 🧠 FONT CACHE HANDLER (Concurrent GUI + Background Task)
# =========================================================
get_cached_fonts() {
    log_debug "Entering get_cached_fonts()"

    # --- If cache exists and is fresh (< 2 minutes) ---
    if [[ -f "$CACHE_FILE" ]]; then
        local age=$(( $(date +%s) - $(stat -c %Y "$CACHE_FILE") ))
        if [[ $age -lt 120 ]]; then
            log_debug "Cache is fresh ($age seconds old), using cached fonts"
            cat "$CACHE_FILE"
            refresh_fonts_cache &  # async background refresh
            log_debug "Triggered background refresh_fonts_cache()"
            return
        fi
    fi

    # --- Otherwise, rebuild cache with concurrent GUI ---
    local gui_pid
    gui_pid=$(show_loading_gui)
    log_debug "show_loading_gui() returned PID $gui_pid"

    (
        log_debug "Starting concurrent font cache rebuild..."
        refresh_fonts_cache &

        wait $!
        log_debug "Rebuild complete. Attempting to close Zenity GUI..."
        kill "$gui_pid" 2>/dev/null || log_debug "Zenity GUI already closed or not found"
        log_debug "Zenity GUI ($gui_pid) closed after rebuild"
    ) &

    # --- Meanwhile, wait for cache to exist before returning ---
    while [[ ! -f "$CACHE_FILE" ]]; do
        sleep 0.2
    done

    log_debug "Cache file detected, continuing"
    cat "$CACHE_FILE"
    log_debug "get_cached_fonts() finished"
}

# =========================================================
# 🧱 Get all fonts (uses cached list)
# =========================================================
get_fonts() {
    get_cached_fonts
}

# =========================================================
# 🌐 Download a font interactively
# =========================================================
download_font() {
    local url target
    url=$(echo "" | walker --dmenu -p "Enter font URL to download")
    [[ -z "$url" ]] && return

    target="$OMARCHY_DIR/$(basename "$url")"
    wget -q -O "$target" "$url"
    notify-send "Omarchy Fonts" "Downloaded $(basename "$url")"
    refresh_fonts_cache
}

# =========================================================
# 🗑️ Remove a font interactively
# =========================================================
remove_font() {
    local fonts choice
    mapfile -t fonts < <(find "$OMARCHY_DIR" -maxdepth 1 -type f \( -iname "*.ttf" -o -iname "*.otf" \) -printf "%f\n" | sort)
    [[ ${#fonts[@]} -eq 0 ]] && { notify-send "Omarchy Fonts" "No local fonts to remove"; return; }

    choice=$(printf '%s\n' "${fonts[@]}" | walker --dmenu -p "Select font to remove")
    [[ -z "$choice" ]] && return

    rm -f "$OMARCHY_DIR/$choice"
    notify-send "Omarchy Fonts" "Removed font: $choice"
    refresh_fonts_cache
}

log_debug() {
    echo "[DEBUG] $*" >> "$HOME/.local/share/omarchy/font-debug.log"
}

# =========================================================
# 🖋️ Select and apply a font
# =========================================================
select_font() {
    local fonts FONT_NAME font_path
    mapfile -t fonts < <(get_fonts)
    [[ ${#fonts[@]} -eq 0 ]] && { notify-send "Omarchy Fonts" "No fonts found. Please download first."; return; }

    FONT_NAME=$(printf '%s\n' "${fonts[@]}" | walker --dmenu -p "Select font to apply")
    [[ -z "$FONT_NAME" ]] && { notify-send "Omarchy Fonts" "No font selected. Aborting."; return; }

    notify-send "Omarchy Fonts" "Applying font: $FONT_NAME"
    log_debug "Selected font: $FONT_NAME"

    # Resolve font path
    font_path="$OMARCHY_DIR/$FONT_NAME"
    if [[ ! -f "$font_path" ]]; then
        font_path=$(fc-match -f '%{file}\n' "$FONT_NAME" | head -n1)
        log_debug "Resolved system font path: $font_path"
        [[ -f "$font_path" ]] || { notify-send "Omarchy Fonts" "Font file not found: $FONT_NAME"; log_debug "Font not found"; return; }
    fi

    log_debug "Running ensure_fontconfig"
    ensure_fontconfig "$FONT_NAME" || log_debug "ensure_fontconfig failed"

    log_debug "Running install_local_font"
    install_local_font "$FONT_NAME" || log_debug "install_local_font failed"

    log_debug "Running write_fontconfig"
    write_fontconfig "$FONT_NAME" || log_debug "write_fontconfig failed"

    log_debug "Running apply_gtk_waybar"
    apply_gtk_waybar "$FONT_NAME" || log_debug "apply_gtk_waybar failed"

    log_debug "Running apply_wezterm"
    apply_wezterm "$FONT_NAME" || log_debug "apply_wezterm failed"

    log_debug "Running update_chromium_fonts"
    update_chromium_fonts "$FONT_NAME" || log_debug "update_chromium_fonts failed"

    log_debug "Running save_state"
    save_state "$FONT_NAME" || log_debug "save_state failed"

    log_debug "Running trigger_restore"
    trigger_restore || log_debug "trigger_restore failed"

    log_debug "✅ Font application completed successfully."
    notify-send "Omarchy Fonts" "✅ Font applied: $FONT_NAME"
    refresh_fonts_cache >/dev/null 2>&1 &
}

# =========================================================
# ⚙️ Helpers
# =========================================================
ensure_fontconfig() {
    local conf="$HOME/.config/fontconfig/conf.d/99-omarchy-font.conf"
    mkdir -p "$(dirname "$conf")"
    [[ -L "$conf" || ! -w "$conf" ]] && { rm -f "$conf"; touch "$conf"; chmod 644 "$conf"; }
}

install_local_font() {
    local FONT="$1"
    local font_file="$OMARCHY_DIR/$FONT"
    [[ -f "$font_file" ]] || return
    mkdir -p "$HOME/.local/share/fonts"
    cp "$font_file" "$HOME/.local/share/fonts/"
    fc-cache -fv > /dev/null
}

write_fontconfig() {
    local FONT="$1"
    local conf="$HOME/.config/fontconfig/conf.d/99-omarchy-font.conf"
    cat > "$conf" <<EOF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <alias>
    <family>monospace</family>
    <prefer><family>$FONT</family></prefer>
  </alias>
  <alias>
    <family>sans-serif</family>
    <prefer><family>$FONT</family></prefer>
  </alias>
  <alias>
    <family>serif</family>
    <prefer><family>$FONT</family></prefer>
  </alias>
</fontconfig>
EOF
    fc-cache -fv > /dev/null
}

apply_gtk_waybar() {
    local FONT="$1"
    local gtk_conf="$HOME/.config/gtk-3.0/settings.ini"
    mkdir -p "$(dirname "$gtk_conf")"
    if grep -q "gtk-font-name" "$gtk_conf" 2>/dev/null; then
        sed -i "s/^gtk-font-name=.*/gtk-font-name=$FONT 10/" "$gtk_conf"
    else
        echo "gtk-font-name=$FONT 10" >> "$gtk_conf"
    fi

    local waybar_style="$HOME/.config/waybar/style.css"
    [[ -f "$waybar_style" ]] && sed -i "s/font-family:.*/font-family: '$FONT', monospace;/" "$waybar_style"
}

apply_wezterm() {
    local FONT="$1"
    local wez="$HOME/.config/wezterm/wezterm.lua"
    [[ -f "$wez" ]] && sed -i "s|font = wezterm.font(.*|font = wezterm.font('$FONT'),|" "$wez"
}

update_chromium_fonts() {
    local FONT="$1"
    local CONFIG_DIR="$HOME/.config"
    local BROWSERS=()
    while IFS= read -r -d $'\0' dir; do
        BROWSERS+=("${dir#$CONFIG_DIR/}")
    done < <(find "$CONFIG_DIR" -maxdepth 1 -type d \( -name "chromium" -o -name "BraveSoftware" -o -name "chrome" -o -name "zen-browser" \) -print0)

    for browser in "${BROWSERS[@]}"; do
        local PREFS="$CONFIG_DIR/$browser/Default/Preferences"
        [ ! -f "$PREFS" ] && continue
        cp "$PREFS" "$PREFS.bak"
        jq --arg font "$FONT" '
            .webkit.webprefs.fixed_font_family = $font |
            .webkit.webprefs.standard_font_family = $font |
            .webkit.webprefs.serif_font_family = $font |
            .webkit.webprefs.sans_serif_font_family = $font
        ' "$PREFS" > "$PREFS.tmp" && mv "$PREFS.tmp" "$PREFS"
    done

    for pid in $(pgrep -x chromium brave chrome zen-browser 2>/dev/null); do
        kill -HUP "$pid" 2>/dev/null || true
    done
}

save_state() {
    mkdir -p "$HOME/.local/share/omarchy"
    echo "$1" > "$HOME/.local/share/omarchy/current-font"
}

trigger_restore() {
    "$HOME/.local/scripts/waks_manager/omarchy-font-restore.sh" --no-notify &
}

# =========================================================
# 🎨 Main Menu (Walker DMenu)
# =========================================================
options=("Download Font" "Remove Font" "Select & Apply Font" "Exit")
choice=$(printf '%s\n' "${options[@]}" | walker --dmenu -p "Omarchy Font Manager")

case "$choice" in
    "Download Font") download_font ;;
    "Remove Font") remove_font ;;
    "Select & Apply Font") select_font ;;
    "Exit" | "") exit 0 ;;
    *) exit 1 ;;
esac
