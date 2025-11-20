#!/bin/bash
echo "🧩 Setting up waks_manager..."

# Setup Rust core if it exists
if [ -d "waks_manager_core" ]; then
    echo "🦀 Setting up Rust backend..."
    cd waks_manager_core
    cargo fetch
    cd ..
fi

# Make scripts executable
chmod +x *.sh
chmod +x scripts/*.sh 2>/dev/null || true

echo "✅ waks_manager setup complete!"
