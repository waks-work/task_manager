use anyhow::{Context, Result};
use clap::{Parser, Subcommand};
use rayon::prelude::*;
use reqwest::blocking::get;
use std::collections::BTreeMap;
use std::env;
use std::fs::{self, File};
use std::io::{BufRead, BufReader, Write};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::thread;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

#[derive(Parser)]
#[command(
    author,
    version,
    about = "Waks font manager core (cache/download/remove/apply)"
)]
struct Cli {
    #[command(subcommand)]
    cmd: Option<Commands>,

    /// Path to fonts directory override (defaults to $HOME/.config/walker/waks/fonts)
    #[arg(long)]
    fonts_dir: Option<PathBuf>,

    /// Path to cache file override (defaults to $HOME/.cache/waks/fonts.list)
    #[arg(long)]
    cache_file: Option<PathBuf>,
}

#[derive(Subcommand)]
enum Commands {
    /// Print cached font list (rebuilds if missing/stale)
    List {},
    /// Force refresh the cache and print
    Refresh {},
    /// Download font by URL to the OMARCHY_DIR
    Download { url: String },
    /// Remove a local font by filename (exact filename as in fonts folder)
    Remove { file: String },
    /// Apply a font family name system-wide (basic)
    Apply { family: String },
    /// Print cache path (debug)
    CachePath {},
}

fn default_fonts_dir() -> PathBuf {
    dirs::home_dir()
        .unwrap_or_else(|| PathBuf::from("."))
        .join(".config/walker/waks/fonts")
}

fn default_cache_file() -> PathBuf {
    dirs::home_dir()
        .unwrap_or_else(|| PathBuf::from("."))
        .join(".cache/waks/fonts.list")
}

fn now_unix() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0)
}

/// Run a shell command and capture stdout as string
fn run_cmd_capture(cmd: &mut Command) -> Result<String> {
    let out = cmd.output().context("failed to run command")?;
    Ok(String::from_utf8_lossy(&out.stdout).into_owned())
}

/// Extract family from a local font file using fc-scan; fallback to filename stem.
fn family_from_file(path: &Path) -> String {
    if let Ok(out) = run_cmd_capture(
        Command::new("fc-scan")
            .arg("--format=%{family}\n")
            .arg(path),
    ) {
        if let Some(first) = out.lines().next() {
            let s = first.trim();
            if !s.is_empty() {
                return s.to_string();
            }
        }
    }
    // fallback
    path.file_stem()
        .and_then(|s| s.to_str())
        .unwrap_or("unknown")
        .to_string()
}

/// Build map family -> font-file (local fonts take precedence)
fn build_fonts_map(local_dir: &Path) -> BTreeMap<String, String> {
    let mut map: BTreeMap<String, String> = BTreeMap::new();

    // Local fonts
    if local_dir.exists() {
        if let Ok(entries) = fs::read_dir(local_dir) {
            for e in entries.flatten() {
                let p = e.path();
                if let Some(ext) = p.extension().and_then(|s| s.to_str()) {
                    let ext = ext.to_lowercase();
                    if ext == "ttf" || ext == "otf" {
                        let fam = family_from_file(&p);
                        map.insert(fam, p.to_string_lossy().into());
                    }
                }
            }
        }
    }

    // System fonts: fc-list : family
    if let Ok(families_raw) = run_cmd_capture(Command::new("sh").arg("-c").arg("fc-list : family"))
    {
        let mut families: Vec<String> = families_raw
            .lines()
            .flat_map(|l| {
                l.split(", ")
                    .map(|s| s.trim().to_string())
                    .collect::<Vec<_>>()
            })
            .filter(|s| !s.is_empty())
            .collect();

        families.sort();
        families.dedup();

        // parallel fc-match lookups
        let sys: Vec<(String, Option<String>)> = families
            .par_iter()
            .map(|fam| {
                let escaped = fam.replace('"', "");
                let cmd = format!("fc-match -f '%{{file}}\\n' \"{}\"", escaped);
                match run_cmd_capture(Command::new("sh").arg("-c").arg(&cmd)) {
                    Ok(out) => (
                        fam.clone(),
                        out.lines().next().map(|s| s.trim().to_string()),
                    ),
                    Err(_) => (fam.clone(), None),
                }
            })
            .collect();

        for (fam, file_opt) in sys {
            if let Some(file) = file_opt {
                map.entry(fam).or_insert(file);
            }
        }
    }

    map
}

fn write_cache_atomic(cache_file: &Path, lines: &[String]) -> Result<()> {
    let tmp = cache_file.with_extension("tmp");
    if let Some(parent) = cache_file.parent() {
        fs::create_dir_all(parent)?;
    }
    let mut f = File::create(&tmp)?;
    for line in lines {
        writeln!(f, "{}", line)?;
    }
    f.flush()?;
    fs::rename(tmp, cache_file)?;
    Ok(())
}

fn refresh_cache_blocking(fonts_dir: &Path, cache_file: &Path) -> Result<()> {
    let map = build_fonts_map(fonts_dir);
    let lines: Vec<String> = map.keys().cloned().collect();
    write_cache_atomic(cache_file, &lines)?;
    Ok(())
}

fn spawn_zenity_progress() -> Result<std::process::Child> {
    // Create persistent GUI using zenity --progress reading from tail -f /dev/null
    // Output redirected to log by caller if desired.
    let child = Command::new("sh")
        .arg("-c")
        .arg("tail -f /dev/null | zenity --progress --title='🎨 Omarchy Fonts' --text=\"⏳ Building Font Cache...\" --pulsate --auto-close --no-cancel --width=400 --height=120 --no-markup")
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
        .context("failed to spawn zenity")?;
    Ok(child)
}

/// Print cached fonts, rebuilding if necessary. If cache is fresh (< 120s) prints quickly and optionally triggers background refresh.
fn print_cached_or_rebuild(fonts_dir: &Path, cache_file: &Path) -> Result<()> {
    let need_rebuild = if cache_file.exists() {
        let meta = cache_file.metadata()?;
        if let Ok(mtime) = meta.modified() {
            if let Ok(age) = SystemTime::now().duration_since(mtime) {
                age.as_secs() >= 120
            } else {
                true
            }
        } else {
            true
        }
    } else {
        true
    };

    if !need_rebuild {
        // print cache
        let f = File::open(cache_file)?;
        let reader = BufReader::new(f);
        for line in reader.lines().flatten() {
            println!("{}", line);
        }
        // spawn background refresh
        let fonts_dir = fonts_dir.to_owned();
        let cache_file = cache_file.to_owned();
        thread::spawn(move || {
            let _ = refresh_cache_blocking(&fonts_dir, &cache_file);
        });
        return Ok(());
    }

    // rebuild in foreground with zenity GUI
    let mut zen = spawn_zenity_progress()?;
    // blocking rebuild (fast due to Rayon)
    refresh_cache_blocking(fonts_dir, cache_file)?;
    // close zenity
    let _ = zen.kill();
    // small wait to allow zenity to close gracefully
    thread::sleep(Duration::from_millis(120));
    // print new cache
    let f = File::open(cache_file)?;
    let reader = BufReader::new(f);
    for line in reader.lines().flatten() {
        println!("{}", line);
    }
    Ok(())
}

/// Download URL into fonts_dir using blocking reqwest
fn download_font(url: &str, fonts_dir: &Path) -> Result<PathBuf> {
    let resp = get(url).context("download failed")?;
    if !resp.status().is_success() {
        anyhow::bail!("download HTTP error: {}", resp.status());
    }
    // derive filename
    let url_path = url.split('/').last().unwrap_or("font.bin");
    let target = fonts_dir.join(url_path);
    fs::create_dir_all(fonts_dir)?;
    let mut out = File::create(&target)?;
    let bytes = resp.bytes().context("reading bytes")?;
    out.write_all(&bytes)?;
    Ok(target)
}

fn install_local_font(fonts_dir: &Path, family: &str) -> Result<()> {
    // If there is a file in fonts_dir with the family name as filename, copy to ~/.local/share/fonts
    // Try filename as family + .* or exact fio
    let candidates: Vec<_> = fs::read_dir(fonts_dir)?
        .filter_map(|e| e.ok())
        .map(|e| e.path())
        .filter(|p| {
            if let Some(fname) = p.file_name().and_then(|s| s.to_str()) {
                // prefer exact match or prefix match
                fname.eq_ignore_ascii_case(family)
                    || fname.to_lowercase().starts_with(&family.to_lowercase())
            } else {
                false
            }
        })
        .collect();

    if candidates.is_empty() {
        // nothing to install
        return Ok(());
    }
    let dest_dir = dirs::home_dir().unwrap().join(".local/share/fonts");
    fs::create_dir_all(&dest_dir)?;
    for c in candidates {
        let dest = dest_dir.join(c.file_name().unwrap());
        fs::copy(&c, &dest)?;
    }
    // run fc-cache
    let _ = Command::new("fc-cache").arg("-fv").output();
    Ok(())
}

fn write_fontconfig_aliases(family: &str) -> Result<()> {
    let conf = dirs::home_dir()
        .unwrap()
        .join(".config/fontconfig/conf.d/99-waks-font.conf");
    if let Some(parent) = conf.parent() {
        fs::create_dir_all(parent)?;
    }
    let content = format!(
        r#"<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <alias>
    <family>monospace</family>
    <prefer><family>{}</family></prefer>
  </alias>
  <alias>
    <family>sans-serif</family>
    <prefer><family>{}</family></prefer>
  </alias>
  <alias>
    <family>serif</family>
    <prefer><family>{}</family></prefer>
  </alias>
</fontconfig>
"#,
        family, family, family
    );
    fs::write(&conf, content)?;
    // update cache
    let _ = Command::new("fc-cache").arg("-fv").output();
    Ok(())
}

fn save_state(family: &str) -> Result<()> {
    let state_dir = dirs::home_dir().unwrap().join(".local/share/waks_manager");
    fs::create_dir_all(&state_dir)?;
    let state_file = state_dir.join("current-font");
    fs::write(state_file, family)?;
    Ok(())
}

fn trigger_restore_script() -> Result<()> {
    // call the existing shell restore script (we assume you will move it to waks_manager path)
    let user_home = dirs::home_dir().unwrap();
    let script = user_home.join(".local/scripts/waks_manager/waks-font-restore.sh");
    if script.exists() {
        let _ = Command::new(script).arg("--no-notify").spawn();
    }
    Ok(())
}

pub fn handle_fonts() -> Result<()> {
    let cli = Cli::parse();
    let fonts_dir = cli.fonts_dir.unwrap_or_else(default_fonts_dir);
    let cache_file = cli.cache_file.unwrap_or_else(default_cache_file);

    match cli.cmd.unwrap_or(Commands::List {}) {
        Commands::List {} => {
            print_cached_or_rebuild(&fonts_dir, &cache_file)?;
        }
        Commands::Refresh {} => {
            // show zenity and rebuild (blocking)
            let mut zen = spawn_zenity_progress().ok();
            refresh_cache_blocking(&fonts_dir, &cache_file)?;
            if let Some(mut c) = zen {
                let _ = c.kill();
            }
        }
        Commands::Download { url } => {
            let p = download_font(&url, &fonts_dir)?;
            println!("{}", p.display());
            // refresh cache async
            let fd = fonts_dir.clone();
            let cf = cache_file.clone();
            thread::spawn(move || {
                let _ = refresh_cache_blocking(&fd, &cf);
            });
        }
        Commands::Remove { file } => {
            let target = fonts_dir.join(&file);
            if target.exists() {
                fs::remove_file(&target)?;
                println!("removed {}", target.display());
            } else {
                println!("not found: {}", target.display());
            }
            // refresh cache async
            let fd = fonts_dir.clone();
            let cf = cache_file.clone();
            thread::spawn(move || {
                let _ = refresh_cache_blocking(&fd, &cf);
            });
        }
        Commands::Apply { family } => {
            // attempt to install local font copies, write fontconfig, save, trigger restore
            install_local_font(&fonts_dir, &family)?;
            write_fontconfig_aliases(&family)?;
            save_state(&family)?;
            trigger_restore_script()?;
            println!("applied {}", family);
            // refresh cache async
            let fd = fonts_dir.clone();
            let cf = cache_file.clone();
            thread::spawn(move || {
                let _ = refresh_cache_blocking(&fd, &cf);
            });
        }
        Commands::CachePath {} => {
            println!("{}", cache_file.display());
        }
    }

    Ok(())
}
