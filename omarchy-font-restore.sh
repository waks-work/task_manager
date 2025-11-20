#!/usr/bin/env bash
# Restore last selected font on startup or via omarchy-font.sh

SILENT=false
if [ "$1" = "--no-notify" ]; then
  SILENT=true
fi

FONT_FILE="$HOME/.local/share/omarchy/current-font"
[ ! -f "$FONT_FILE" ] && exit 0

font=$(cat "$FONT_FILE")

# -------------------------------------
# 🧹 Clean up any leftover root symlink
# -------------------------------------
if [ -L "$HOME/.config/fontconfig/conf.d/99-omarchy-font.conf" ]; then
  rm -f "$HOME/.config/fontconfig/conf.d/99-omarchy-font.conf"
fi

# -------------------------------------
# 🧱 Apply user-level fontconfig (no sudo)
# -------------------------------------
mkdir -p "$HOME/.config/fontconfig/conf.d"
cat > "$HOME/.config/fontconfig/conf.d/99-omarchy-font.conf" <<EOF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <alias>
    <family>monospace</family>
    <prefer><family>$font</family></prefer>
  </alias>
  <alias>
    <family>sans-serif</family>
    <prefer><family>$font</family></prefer>
  </alias>
  <alias>
    <family>serif</family>
    <prefer><family>$font</family></prefer>
  </alias>
</fontconfig>
EOF

fc-cache -fv >/dev/null 2>&1

# -------------------------------------
# 🖼 GTK / QT Fonts
# -------------------------------------
gsettings set org.gnome.desktop.interface monospace-font-name "$font 11" 2>/dev/null
gsettings set org.gnome.desktop.interface font-name "$font 11" 2>/dev/null
gsettings set org.gnome.desktop.wm.preferences titlebar-font "$font 11" 2>/dev/null

mkdir -p "$HOME/.config/qt5ct"
echo "[Fonts]" > "$HOME/.config/qt5ct/qt5ct.conf"
echo "font=$font,11,-1,5,50,0,0,0,0,0" >> "$HOME/.config/qt5ct/qt5ct.conf"

# -------------------------------------
# 🧭 Waybar refresh
# -------------------------------------
if grep -q "font-family" "$HOME/.config/waybar/style.css" 2>/dev/null; then
    sed -i "s/font-family:.*/font-family: '$font';/" "$HOME/.config/waybar/style.css"
    pkill -USR2 waybar 2>/dev/null
fi

# -------------------------------------
# ✅ Notification
# -------------------------------------
if [ "$SILENT" = false ]; then
  notify-send "Omarchy Fonts" "Restored font: $font"
fi

