#!/usr/bin/env bash
# =========================================================
# Qutebrowser Wrapper for Omarchy Menu System
# Converts Chromium-style flags to qutebrowser behavior
# =========================================================
set -euo pipefail
IFS=$'\n\t'

# Default qutebrowser command
QUTEBROWSER_CMD="qutebrowser"
CONFIG_DIR="$HOME/.config/qutebrowser"

# Parse arguments
URL=""
APP_CLASS=""
APP_TITLE=""
USER_DATA_DIR=""
FULLSCREEN=false

while [[ $# -gt 0 ]]; do
    case $1 in
        --app=*)
            URL="${1#*=}"
            shift
            ;;
        --app)
            URL="$2"
            shift 2
            ;;
        --class=*)
            APP_CLASS="${1#*=}"
            shift
            ;;
        --class)
            APP_CLASS="$2"
            shift 2
            ;;
        --name=*)
            APP_TITLE="${1#*=}"
            shift
            ;;
        --name)
            APP_TITLE="$2"
            shift 2
            ;;
        --user-data-dir=*)
            USER_DATA_DIR="${1#*=}"
            shift
            ;;
        --user-data-dir)
            USER_DATA_DIR="$2"
            shift 2
            ;;
        --fullscreen)
            FULLSCREEN=true
            shift
            ;;
        *)
            # Assume it's a URL or other qutebrowser argument
            if [[ "$1" =~ ^https?:// ]]; then
                URL="$1"
            fi
            shift
            ;;
    esac
done

# If no URL specified, use brave search
URL="${URL:-https://search.brave.com}"

# Create app-specific config directory
if [[ -n "$USER_DATA_DIR" ]]; then
    APP_CONFIG_DIR="$USER_DATA_DIR"
else
    APP_CONFIG_DIR="$CONFIG_DIR/app-profiles/$(echo "$URL" | sed 's|[^a-zA-Z0-9]|_|g')"
fi

mkdir -p "$APP_CONFIG_DIR"

# Create app-specific config
if [[ ! -f "$APP_CONFIG_DIR/config.py" ]]; then
    cat > "$APP_CONFIG_DIR/config.py" << PYTHON
config.load_autoconfig(False)

# App-specific settings
c.window.title_format = "${APP_TITLE:-Omarchy App} - {current_title}"
c.tabs.show = 'never'
c.statusbar.show = 'never'
c.tabs.position = 'left' 
c.tabs.width = '5%'
c.scrolling.smooth = True

# Force dark mode
c.colors.webpage.darkmode.enabled = True
c.colors.webpage.preferred_color_scheme = 'dark'

# Minimal UI
c.completion.open_categories = []
c.tabs.padding = {'bottom': 1, 'left': 1, 'right': 1, 'top': 1}
c.statusbar.padding = {'bottom': 0, 'left': 0, 'right': 0, 'top': 0}

# Single site focus
c.url.start_pages = ['$URL']
c.url.default_page = '$URL'

# Window behavior
c.tabs.last_close = 'close'
c.window.fullscreen = $FULLSCREEN

# User agent for compatibility
c.content.headers.user_agent = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Safari/537.36'

print("App mode: $URL")
PYTHON
fi

# Build qutebrowser command
CMD=("$QUTEBROWSER_CMD" --target window --basedir "$APP_CONFIG_DIR")

# Add the URL
CMD+=("$URL")

# Execute
echo "🚀 Launching: $URL"
echo "📁 Config: $APP_CONFIG_DIR"
echo "🏷️  Class: $APP_CLASS"
echo "🔖 Title: $APP_TITLE"

exec "${CMD[@]}"
