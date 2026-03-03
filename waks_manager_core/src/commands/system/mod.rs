use clap::Subcommand;
use anyhow::Result;

pub mod fonts;

#[derive(Subcommand)]
pub enum SystemCommands {
    /// Font management operations
    Fonts,
}

pub fn handle_system(subcommand: SystemCommands) -> Result<()> {
    match subcommand {
        SystemCommands::Fonts => fonts::handle_fonts(),
    }
}
