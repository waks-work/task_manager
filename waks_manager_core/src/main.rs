use clap::{Parser, Subcommand};
use anyhow::Result;

mod commands;

#[derive(Parser)]
#[command(name = "waks_manager")]
#[command(about = "System management suite", long_about = None)]
struct Cli {
    #[command(subcommand)]
    command: Commands,
}

#[derive(Subcommand)]
enum Commands {
    /// Menu system commands
    Menu {
        #[command(subcommand)]
        subcommand: commands::menu::MenuCommands,
    },
    /// Application launchers
    Launch {
        app: String,
    },
    /// System operations
    System {
        #[command(subcommand)]
        subcommand: commands::system::SystemCommands,
    },
    /// Quick fixes
    Fix {
        target: String,
    },
}

fn main() -> Result<()> {
    let cli = Cli::parse();

    match cli.command {
        Commands::Menu { subcommand } => commands::menu::handle_menu(subcommand),
        Commands::Launch { app } => commands::launchers::handle_launch(&app),
        Commands::System { subcommand } => commands::system::handle_system(subcommand),
        Commands::Fix { target } => commands::utils::handle_fix(&target),
    }
}
