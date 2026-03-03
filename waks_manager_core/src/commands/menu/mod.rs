use clap::Subcommand;
use anyhow::Result;

#[derive(Subcommand)]
pub enum MenuCommands {
    /// Main menu
    Main,
}

pub fn handle_menu(subcommand: MenuCommands) -> Result<()> {
    match subcommand {
        MenuCommands::Main => {
            println!("Main menu - TODO: Implement");
            Ok(())
        }
    }
}
