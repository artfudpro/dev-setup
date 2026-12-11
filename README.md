# dev-setup

One-command setup for a new development machine. Instead of spending an
afternoon installing tools by hand on every new laptop, clone this repo
and run one script — it installs the same dev toolset on macOS, Linux,
or Windows, and drops in a few sensible dotfiles.

## The problem

A fresh machine means re-installing Git, Node.js, Python, Docker, VS Code,
and a dozen small CLI tools, then re-creating your shell aliases and editor
settings from memory. This repo turns that into one reviewed, repeatable,
idempotent script per platform.

## Quick start

```bash
git clone https://github.com/artfudpro/dev-setup.git
cd dev-setup
```

**Always dry-run first** — it prints exactly what would be installed or
changed, and changes nothing:

```bash
# macOS
./setup-macos.sh --dry-run

# Debian / Ubuntu Linux
./setup-linux.sh --dry-run

# Windows (PowerShell)
.\setup-windows.ps1 -DryRun
```

If the dry-run output looks right, run it for real:

```bash
./setup-macos.sh      # macOS
./setup-linux.sh      # Linux (uses sudo where needed)
```

```powershell
.\setup-windows.ps1   # Windows
```

Then restart your terminal (or `source ~/.zshrc` / `source ~/.bashrc`) so
the new aliases and PATH entries take effect.

### Options

| Flag | Shell scripts | PowerShell | Meaning |
| --- | --- | --- | --- |
| `--dry-run` / `-DryRun` | ✅ | ✅ | Print actions only, change nothing |
| `--skip-dotfiles` / `-SkipDotfiles` | ✅ | ✅ | Install tools only, skip dotfiles |
| `--help` / `-h` | ✅ | — | Show usage |

## What gets installed

The toolset lives in [`tools.txt`](tools.txt) — a single shared list that
all three scripts read, so the platforms stay in sync. Edit that file to
add or remove a tool.

| Tool | macOS (Homebrew) | Linux (apt) | Windows (winget) | What it is |
| --- | --- | --- | --- | --- |
| git | `git` | `git` | `Git.Git` | Version control |
| node | `node` | `nodejs` (NodeSource LTS 22) | `OpenJS.NodeJS.LTS` | JavaScript runtime (LTS) |
| python3 | `python@3.12` | `python3` | `Python.Python.3.12` | Python 3 |
| docker | Docker Desktop (cask) | `docker.io` | Docker Desktop | Containers |
| vscode | VS Code (cask) | `code` (Microsoft repo) | `Microsoft.VisualStudioCode` | Editor |
| gh | `gh` | `gh` | `GitHub.cli` | GitHub CLI |
| jq | `jq` | `jq` | `jqlang.jq` | JSON processor |
| curl | `curl` | `curl` | `cURL.cURL` | HTTP client |
| wget | `wget` | `wget` | `GNU.Wget` | File downloader |
| ripgrep | `ripgrep` | `ripgrep` | `BurntSushi.ripgrep.MSVC` | Fast text search (`rg`) |
| fd | `fd` | `fd-find` (`fdfind`) | `sharkdp.fd` | Fast file finder |
| bat | `bat` | `bat` (`batcat`) | `sharkdp.bat` | `cat` with syntax highlighting |
| htop | `htop` | `htop` | — (not on winget) | Interactive process viewer |
| tree | `tree` | `tree` | — (not on winget) | Directory tree listing |
| make | `make` | `build-essential` | `GnuWin32.Make` | Build tools |

Platform notes:

- **macOS:** Homebrew is installed first if it is missing (Apple Silicon:
  `/opt/homebrew`, Intel: `/usr/local`).
- **Linux:** only Debian, Ubuntu, and derivatives (e.g. Linux Mint,
  Pop!_OS) are supported — the script checks `/etc/os-release` and exits
  with a clear error on anything else. Node.js comes from the NodeSource
  repo (current LTS) instead of the often outdated distro package, and
  VS Code comes from Microsoft's repo; both repos are added only when the
  tool is actually missing. Your user is added to the `docker` group
  (log out and back in for it to take effect).
- **Windows:** requires `winget` (ships with Windows 10 1709+ / 11 via
  App Installer). Docker Desktop may prompt for elevation. `htop` and
  `tree` are not available via winget and are skipped with a note.

## Dotfiles

The scripts install the files in [`dotfiles/`](dotfiles/) — but **never
overwrite anything you already have**. If a target file exists, the
script leaves it alone and tells you to merge by hand.

| File | Installed to | What it is |
| --- | --- | --- |
| `dotfiles/.gitconfig` | `~/.gitconfig` | Example Git config: `main` as default branch, handy aliases (`st`, `co`, `lg`, …). **Edit the `[user]` name/email placeholders before use.** |
| `dotfiles/aliases.sh` | appended to `~/.zshrc` and/or `~/.bashrc` | Shell aliases (`ll`, `gs`, `gd`, …), safe `cp`/`mv`/`rm` prompts, `mkcd` and `myip` helpers. Appended once only, guarded by a marker comment, so re-running setup does not duplicate it. |
| `dotfiles/vscode-settings.json` | VS Code user settings folder | Example editor settings: format on save, trim trailing whitespace, 2-space tabs, rulers at 80/120. |

On Windows only the `.gitconfig` and VS Code settings are installed —
`aliases.sh` is written for bash/zsh (Git Bash, WSL); it is not added to
your PowerShell profile automatically.

## Idempotency

Running a setup script twice is safe:

- Tools that are already installed are detected (via the `check_command`
  in `tools.txt`) and skipped with a `[skip]` message.
- Existing dotfiles are never overwritten; aliases are appended only if
  their marker comment is not already present.
- Package repos (NodeSource, Microsoft) are added only if missing.

## Safety — read before running

- **Review the scripts first.** They install software and modify your
  shell config. Read `setup-macos.sh` / `setup-linux.sh` /
  `setup-windows.ps1` (and `tools.txt`) before you run them, and run
  `--dry-run` / `-DryRun` first.
- **Run as your own user.** The Linux script uses `sudo` only for the
  package steps; the macOS/Windows scripts do not need admin except
  where an installer itself asks (e.g. Docker Desktop on Windows).
- **Third-party repos:** the Linux script adds the NodeSource and
  Microsoft package repos, but only when Node.js / VS Code are missing.
- **Docker group:** on Linux your user is added to the `docker` group,
  which grants access to the Docker daemon — understand that this is
  effectively root-equivalent on a single-user machine.
- **No secrets:** this repo contains no passwords, keys, or credentials.
  The `.gitconfig` ships with placeholder name/email — fill in your own.
- **Customise:** edit `tools.txt` to change the toolset, or run with
  `--skip-dotfiles` / `-SkipDotfiles` if you manage dotfiles yourself.

## Uninstalling

There is no uninstall script — remove tools with your platform's package
manager (`brew uninstall …`, `sudo apt remove …`,
`winget uninstall …`) and delete the dotfile additions by hand (remove
the block between the `dev-setup aliases` markers in your shell rc file).

## License

MIT — see [LICENSE](LICENSE).
