#!/usr/bin/env bash
# Create a special fullscreen config
CONFIG_DIR="$HOME/.config/qutebrowser"
APP_CONFIG_DIR="$CONFIG_DIR/app-profiles/youtube_fullscreen"
mkdir -p "$APP_CONFIG_DIR"

# Create fullscreen config
cat > "$APP_CONFIG_DIR/config.py" << 'PYTHON'
config.load_autoconfig(False)
c.window.fullscreen = True
c.tabs.show = 'never'
c.statusbar.show = 'never'
c.url.start_pages = ['https://youtube.com']
c.url.default_page = 'https://youtube.com'
c.content.headers.user_agent = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Safari/537.36'
PYTHON

qutebrowser --target window --basedir "$APP_CONFIG_DIR" https://youtube.com &
echo "🎬 YouTube Fullscreen launched!"
