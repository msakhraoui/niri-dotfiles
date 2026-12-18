#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
SKIP_PACKAGES=0
ASSUME_YES=0

PACKAGES=(
  niri xwayland-satellite xdg-desktop-portal-gnome xdg-desktop-portal-gtk
  kitty fastfetch grim slurp wl-clipboard brightnessctl
  fuzzel fish git neovim starship noctalia-git
  dolphin gtklock mate-polkit
)

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*" >&2; }
die() {
  printf '\033[1;31m[x]\033[0m %s\n' "$*" >&2
  exit 1
}

for arg in "$@"; do
  case "$arg" in
  --no-packages) SKIP_PACKAGES=1 ;;
  -y | --yes) ASSUME_YES=1 ;;
  -h | --help)
    echo "Usage: ./install.sh [--no-packages] [-y]"
    exit 0
    ;;
  *) die "unknown option: $arg" ;;
  esac
done

[ "$EUID" -ne 0 ] || die "do not run as root"
[ -f /etc/os-release ] || die "cannot detect the OS"
# shellcheck disable=SC1091
. /etc/os-release
[ "${ID:-}" = "fedora" ] || die "Fedora only (detected: ${PRETTY_NAME:-unknown})"
[ -d "$REPO_DIR/config" ] || die "config/ not found in $REPO_DIR"

if [ "$ASSUME_YES" -eq 0 ]; then
  if [ "$SKIP_PACKAGES" -eq 0 ]; then
    echo "This enables the COPRs yalter/niri-git and lionheartp/Hyprland and the Terra repo,"
    echo "and installs the packages."
  fi
  echo "It replaces your niri, kitty, nvim, fish, fuzzel, fastfetch, starship and noctalia configs."
  echo "Backups go to $BACKUP_DIR"
  read -rp "Continue? [y/N] " ans
  [[ "$ans" =~ ^[Yy]$ ]] || die "aborted"
fi

install_packages() {
  log "Enabling repos"
  sudo dnf install -y 'dnf-command(copr)'
  sudo dnf copr enable -y yalter/niri-git
  sudo dnf copr enable -y lionheartp/Hyprland
  rpm -q terra-release >/dev/null 2>&1 ||
    sudo dnf install -y --nogpgcheck \
      --repofrompath 'terra,https://repos.fyralabs.com/terra$releasever' terra-release

  log "Installing packages"
  sudo dnf install -y "${PACKAGES[@]}"
}

install_cfg() {
  local src="$REPO_DIR/$1" dst="$2"
  [ -e "$src" ] || {
    warn "missing $1, skipped"
    return 0
  }
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    mkdir -p "$BACKUP_DIR"
    mv "$dst" "$BACKUP_DIR/$(basename "$dst")"
    warn "backed up $dst"
  fi
  mkdir -p "$(dirname "$dst")"
  cp -a "$src" "$dst"
  log "installed $dst"
}

if [ "$SKIP_PACKAGES" -eq 0 ]; then
  install_packages
fi

install_cfg config/niri "$HOME/.config/niri"
install_cfg config/kitty "$HOME/.config/kitty"
install_cfg config/fastfetch "$HOME/.config/fastfetch"
install_cfg config/fish "$HOME/.config/fish"
install_cfg config/nvim "$HOME/.config/nvim"
install_cfg config/fuzzel "$HOME/.config/fuzzel"
install_cfg config/starship.toml "$HOME/.config/starship.toml"

NOCTALIA_SETTINGS="$HOME/.local/state/noctalia/settings.toml"
install_cfg config/noctalia/settings.toml "$NOCTALIA_SETTINGS"
if [ -f "$NOCTALIA_SETTINGS" ]; then
  sed -i "s|__HOME__|$HOME|g" "$NOCTALIA_SETTINGS"
fi

log "Copying wallpapers"
mkdir -p "$HOME/Pictures/Wallpapers"
cp --update=none "$REPO_DIR"/pictures/wallpapers/* "$HOME/Pictures/Wallpapers/"

log "Done. Log out and pick the Niri session at the login screen."
if [ -d "$BACKUP_DIR" ]; then
  log "Backups: $BACKUP_DIR"
fi
