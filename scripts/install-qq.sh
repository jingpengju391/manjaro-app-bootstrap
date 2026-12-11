#!/usr/bin/env bash
set -Eeuo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
[[ $EUID -ne 0 ]] || die 'Run as your desktop user, without sudo.'
[[ $(uname -m) == x86_64 ]] || die 'Requires x86_64.'
command -v pacman >/dev/null || die 'Requires pacman.'
source_file="$project_dir/assets/QQ.AppImage"
[[ -f "$source_file" && ! -L "$source_file" ]] || die 'Missing bundled QQ AppImage.'
checksum="$(grep -E '^[0-9a-f]{64}  QQ[.]AppImage$' "$project_dir/assets/SHA256SUMS")"
[[ -n "$checksum" ]] || die 'Missing QQ checksum.'
(cd "$project_dir/assets" && printf '%s\n' "$checksum" | sha256sum --check -)

dependencies=(alsa-lib gtk3 libcups libxss libxtst nss ttf-liberation libnotify libsecret
  xdg-utils dbus python xdotool xorg-xprop util-linux)
if ! pacman -Q "${dependencies[@]}" >/dev/null 2>&1; then
  sudo pacman -Syu --needed --noconfirm "${dependencies[@]}"
fi

applications="$HOME/Applications"
bin_dir="$HOME/.local/bin"
desktop_dir="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
mkdir -p "$applications" "$bin_dir" "$desktop_dir"
staging="$(mktemp -d -- "$applications/.qq-install.XXXXXX")"
trap 'rm -rf -- "$staging"' EXIT
install -m 0755 "$source_file" "$staging/QQ.AppImage"
(cd "$staging" && ./QQ.AppImage --appimage-extract >/dev/null)
[[ -x "$staging/squashfs-root/AppRun" && -x "$staging/squashfs-root/qq" &&
   -s "$staging/squashfs-root/qq.png" ]] || die 'Invalid extracted QQ application.'
install -m 0755 "$project_dir/scripts/qq" "$project_dir/scripts/qq-show" "$staging"
cat > "$staging/qq.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=QQ
Comment=腾讯 QQ
Exec="$bin_dir/qq" %U
TryExec=$bin_dir/qq
Icon=$applications/QQ/qq.png
Terminal=false
Categories=Network;InstantMessaging;
StartupNotify=true
StartupWMClass=QQ
EOF

stamp="$(date +%Y%m%d-%H%M%S)-$$"
backup_dir="$HOME/.local/share/manjaro-app-bootstrap/backups/qq-$stamp"
backup() {
  if [[ -e "$1" || -L "$1" ]]; then
    mkdir -p "$backup_dir"
    mv -- "$1" "$backup_dir/$2"
  fi
}
backup "$applications/QQ.AppImage" QQ.AppImage
backup "$applications/QQ" QQ
backup "$bin_dir/qq" qq
backup "$bin_dir/qq-show" qq-show
backup "$desktop_dir/qq.desktop" qq.desktop
mv -- "$staging/QQ.AppImage" "$applications/QQ.AppImage"
mv -- "$staging/squashfs-root" "$applications/QQ"
mv -- "$staging/qq" "$staging/qq-show" "$bin_dir"
mv -- "$staging/qq.desktop" "$desktop_dir/qq.desktop"
if command -v update-desktop-database >/dev/null; then update-desktop-database "$desktop_dir"; fi
printf 'QQ installed. Open QQ from the application menu or run qq. Backups: %s\n' "$backup_dir"
