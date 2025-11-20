#!/bin/bash
echo "🔧 Fixing qutebrowser configuration..."

# Fix downloads.position error
sed -i "s/c.downloads.position = 'none'/c.downloads.position = 'bottom'/" ~/.config/qutebrowser/config.py

# Fix cache size conflict (remove duplicate setting)
sed -i '/c.content.cache.size = 0/d' ~/.config/qutebrowser/config.py

# Fix cookie setting conflict
sed -i "s/c.content.cookies.accept = 'no-3rdparty'/c.content.cookies.accept = 'all'/" ~/.config/qutebrowser/config.py

echo "✅ Fixed configuration errors"
echo "🚀 Restarting qutebrowser..."

pkill -f qutebrowser
sleep 2
qutebrowser &
