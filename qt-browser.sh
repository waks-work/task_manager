#!/usr/bin/env bash
# =========================================================
# Omarchy Qt Browser Launcher (Fixed)
# - Uses main qutebrowser config while supporting app mode
# - Respects your existing configuration
# - Minimal UI for web apps
# =========================================================
set -euo pipefail
IFS=$'\n\t'

APP_URL=""
APP_CLASS=""
APP_TITLE=""
USER_DATA_DIR=""
FULLSCREEN=false
APP_MODE=false

# --- Parse Chromium-style flags ---
while [[ $# -gt 0 ]]; do
    case $1 in
        --app=*)
            APP_URL="${1#*=}"
            APP_MODE=true
            shift ;;
        --app)
            APP_URL="$2"
            APP_MODE=true
            shift 2 ;;
        --class=*)
            APP_CLASS="${1#*=}"
            shift ;;
        --class)
            APP_CLASS="$2"
            shift 2 ;;
        --name=*)
            APP_TITLE="${1#*=}"
            shift ;;
        --name)
            APP_TITLE="$2"
            shift 2 ;;
        --user-data-dir=*)
            USER_DATA_DIR="${1#*=}"
            shift ;;
        --user-data-dir)
            USER_DATA_DIR="$2"
            shift 2 ;;
        --fullscreen)
            FULLSCREEN=true
            shift ;;
        -a|--app-mode)
            APP_MODE=true
            shift ;;
        *)
            [[ "$1" =~ ^https?:// ]] && APP_URL="$1"
            shift ;;
    esac
done

# --- Defaults ---
APP_URL="${APP_URL:-https://search.brave.com}"
APP_CLASS="${APP_CLASS:-qutebrowser}"
APP_TITLE="${APP_TITLE:-$APP_CLASS}"

# --- Build command ---
CMD=(qutebrowser --target window)

# --- App mode: Create minimal config overlay ---
if [[ "$APP_MODE" == true ]]; then
    echo "📱 App mode: $APP_URL"
    
    # Create temporary config for app-specific settings
    TEMP_CONFIG=$(mktemp)
    cat > "$TEMP_CONFIG" << EOF
# App-specific minimal UI settings
config.set('tabs.show', 'never')
config.set('statusbar.show', 'never') 
config.set('scrolling.bar', 'never')
config.set('downloads.position', 'bottom')
config.set('messages.timeout', 1000)
config.set('statusbar.widgets', [])

# Single site focus
config.set('url.start_pages', ['$APP_URL'])
config.set('url.default_page', '$APP_URL')

print("🔮 App mode: $APP_TITLE")
EOF
    
    CMD+=(--config-py "$TEMP_CONFIG")
    
    # Clean up temp file on exit
    trap 'rm -f "$TEMP_CONFIG"' EXIT
fi

# --- Add URL ---
CMD+=("$APP_URL")

# --- Execute ---
echo "🚀 Launching: $APP_URL"
[[ "$APP_MODE" == true ]] && echo "🎯 Mode: App (minimal UI)" || echo "🎯 Mode: Normal"

# Check if qutebrowser is already running
if pgrep -x "qutebrowser" >/dev/null; then
    echo "🌐 Qutebrowser running — opening new window..."
else
    echo "🆕 Starting new instance..."
fi

exec "${CMD[@]}"
