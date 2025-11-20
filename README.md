# waks_manager - System Management Suite

A comprehensive system management tool with shell scripts and Rust backend.

**Location**: `/home/waks_work/.local/scripts/waks_manager/`

## 🚀 Quick Start
```bash
# Run any management script
./menu-main.sh

# Build Rust core
cd waks_manager_core && cargo build

# Development
./scripts/dev.sh
## Architecture
**Shell Frontend:** Menu system and application launchers
**Rust Backend:** Core functionality in waks_manager_core/
**Hybrid:** Shell scripts call Rust binaries where needed

## Project Structure
```text
waks_manager/
├── *.sh                 # Main shell scripts (400-800 lines each)
├── waks_manager_core/   # Rust backend
├── scripts/             # Development automation
├── .github/            # CI/CD
├── docs/               # Documentation
└── icons/ -> symlinks```
