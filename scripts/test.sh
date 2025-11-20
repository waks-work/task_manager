#!/bin/bash
echo "🧪 Testing waks_manager..."

# Test Rust core
if [ -d "waks_manager_core" ]; then
    echo "🦀 Testing Rust backend..."
    cd waks_manager_core
    cargo test
    cd ..
fi

# Test shell script syntax
echo "🐚 Checking shell script syntax..."
find . -name "*.sh" -exec bash -n {} \; && echo "✅ Shell syntax OK"

echo "✅ Tests completed!"
