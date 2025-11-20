#!/bin/bash
echo "🔧 Starting waks_manager development..."

# Build Rust core if it exists
if [ -d "waks_manager_core" ]; then
    echo "🦀 Building Rust core..."
    cd waks_manager_core
    cargo build
    cd ..
fi

echo "🎉 Development environment ready!"
echo "💡 Test shell scripts directly: ./menu-main.sh"
echo "💡 Build Rust: cd waks_manager_core && cargo build"
