# waks_manager Porting Strategy

## Current State
- 20+ shell scripts (400-800 lines each)
- Rust core for heavy lifting
- Working production system

## Porting Philosophy
**Incremental, not disruptive**
- Keep all scripts working during transition
- Port functionality to Rust gradually
- Shell scripts become thin wrappers
- No big-bang rewrites

## Phase 1: Template & Structure ✅
- Add development infrastructure
- CI/CD for both components
- Keep all existing functionality

## Phase 2: Identify Candidates
- Scripts with complex logic → port to Rust
- Scripts with simple launches → keep as shell
- Common utilities → Rust library

## Phase 3: Gradual Migration
- Add Rust equivalents alongside scripts
- Update scripts to call Rust binaries
- Eventually deprecate shell versions

## Benefits
- Zero downtime during migration
- Leverage Rust performance where needed
- Keep shell simplicity where appropriate
- Professional development workflow
