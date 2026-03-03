#[derive(Debug, PartialEq, Clone)]
pub enum DesktopEnvironment {
    Hyprland,
    Dwl,
    Unknown(String),
}

pub struct Session {
    #[allow(dead_code)]
    display: String,
    pub desktop: DesktopEnvironment,
}

// src/core/session.rs
impl Session {
    pub fn detect() -> Self {
        let display = std::env::var("WAYLAND_DISPLAY").unwrap_or_else(|_| "wayland-0".into());

        // If we are in a nested session (like dwl started from hyprland)
        // the display is usually wayland-1
        let desktop = if std::env::var("HYPRLAND_INSTANCE_SIGNATURE").is_ok() {
            DesktopEnvironment::Hyprland
        } else if display == "wayland-1"
            || std::env::var("XDG_CURRENT_DESKTOP")
                .unwrap_or_default()
                .contains("dwl")
        {
            DesktopEnvironment::Dwl
        } else {
            DesktopEnvironment::Unknown("None".into())
        };

        Self { display, desktop }
    }
}
