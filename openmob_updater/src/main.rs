use anyhow::{bail, Context, Result};
use clap::{Args, Parser, Subcommand, ValueEnum};
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::thread;
use std::time::Duration;

#[derive(Parser)]
#[command(name = "openmob-updater")]
#[command(about = "Applies OpenMob updates after the Hub exits")]
struct Cli {
    #[command(subcommand)]
    command: Commands,
}

#[derive(Subcommand)]
enum Commands {
    Apply(ApplyCommand),
}

#[derive(Args)]
struct ApplyCommand {
    #[arg(value_enum)]
    kind: ApplyKind,
    #[arg(long)]
    package: PathBuf,
    #[arg(long)]
    wait_pid: Option<u32>,
    #[arg(long)]
    relaunch: PathBuf,
    #[arg(long)]
    target: Option<PathBuf>,
}

#[derive(Clone, ValueEnum)]
enum ApplyKind {
    WindowsInstaller,
    LinuxAppimage,
}

fn main() -> Result<()> {
    let cli = Cli::parse();
    match cli.command {
        Commands::Apply(cmd) => apply(cmd),
    }
}

fn apply(cmd: ApplyCommand) -> Result<()> {
    if let Some(pid) = cmd.wait_pid {
        wait_for_pid_exit(pid);
    }

    match cmd.kind {
        ApplyKind::WindowsInstaller => apply_windows_installer(&cmd),
        ApplyKind::LinuxAppimage => apply_linux_appimage(&cmd),
    }
}

#[cfg(windows)]
fn apply_windows_installer(cmd: &ApplyCommand) -> Result<()> {
    let status = Command::new(&cmd.package)
        .args([
            "/VERYSILENT",
            "/SUPPRESSMSGBOXES",
            "/NORESTART",
            "/SP-",
        ])
        .status()
        .with_context(|| format!("failed to start installer {}", cmd.package.display()))?;

    if !status.success() {
        bail!("installer exited with status {}", status);
    }

    Command::new(&cmd.relaunch)
        .spawn()
        .with_context(|| format!("failed to relaunch {}", cmd.relaunch.display()))?;

    Ok(())
}

#[cfg(not(windows))]
fn apply_windows_installer(_cmd: &ApplyCommand) -> Result<()> {
    bail!("windows installer apply is only supported on Windows");
}

#[cfg(target_os = "linux")]
fn apply_linux_appimage(cmd: &ApplyCommand) -> Result<()> {
    let target = cmd
        .target
        .as_ref()
        .context("linux appimage apply requires --target")?;

    if !cmd.package.exists() {
        bail!("package does not exist: {}", cmd.package.display());
    }

    if let Some(parent) = target.parent() {
        fs::create_dir_all(parent)
            .with_context(|| format!("failed to create {}", parent.display()))?;
    }

    let temp_target = target.with_extension("AppImage.tmp");
    fs::copy(&cmd.package, &temp_target).with_context(|| {
        format!(
            "failed to copy {} to {}",
            cmd.package.display(),
            temp_target.display()
        )
    })?;

    make_executable(&temp_target)?;
    fs::rename(&temp_target, target).with_context(|| {
        format!(
            "failed to replace target {} with {}",
            target.display(),
            temp_target.display()
        )
    })?;

    Command::new(&cmd.relaunch)
        .spawn()
        .with_context(|| format!("failed to relaunch {}", cmd.relaunch.display()))?;

    Ok(())
}

#[cfg(not(target_os = "linux"))]
fn apply_linux_appimage(_cmd: &ApplyCommand) -> Result<()> {
    bail!("linux appimage apply is only supported on Linux");
}

fn wait_for_pid_exit(pid: u32) {
    for _ in 0..120 {
        if !process_is_running(pid) {
            return;
        }
        thread::sleep(Duration::from_millis(500));
    }
}

#[cfg(target_os = "linux")]
fn process_is_running(pid: u32) -> bool {
    Path::new(&format!("/proc/{pid}")).exists()
}

#[cfg(windows)]
fn process_is_running(pid: u32) -> bool {
    let output = Command::new("tasklist")
        .args(["/FI", &format!("PID eq {pid}")])
        .output();
    match output {
        Ok(result) => String::from_utf8_lossy(&result.stdout).contains(&pid.to_string()),
        Err(_) => false,
    }
}

#[cfg(not(any(target_os = "linux", windows)))]
fn process_is_running(_pid: u32) -> bool {
    false
}

#[cfg(target_os = "linux")]
fn make_executable(path: &Path) -> Result<()> {
    use std::os::unix::fs::PermissionsExt;

    let mut perms = fs::metadata(path)?.permissions();
    perms.set_mode(0o755);
    fs::set_permissions(path, perms)
        .with_context(|| format!("failed to chmod {}", path.display()))?;
    Ok(())
}

#[cfg(not(target_os = "linux"))]
fn make_executable(_path: &Path) -> Result<()> {
    Ok(())
}
