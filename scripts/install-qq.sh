#!/usr/bin/env bash
set -Eeuo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ $0 == "${BASH_SOURCE[0]}" ]]; then
  exec bash "$project_dir/install.sh" --qq-only "$@"
fi
[[ $EUID -ne 0 ]] || die 'Run as your desktop user, without sudo.'
[[ $(uname -m) == x86_64 ]] || die 'Requires x86_64.'
command -v pacman >/dev/null || die 'Requires pacman.'
source_file="$project_dir/assets/QQ.AppImage"

dependencies=(desktop-file-utils gdk-pixbuf2 alsa-lib gtk3 libcups libxss libxtst nss ttf-liberation libnotify libsecret
  xdg-utils dbus python xdotool xorg-xprop util-linux)
if ! pacman -Q "${dependencies[@]}" >/dev/null 2>&1; then
  sudo pacman -Syu --needed --noconfirm "${dependencies[@]}"
fi

applications="$HOME/Applications"
bin_dir="$HOME/.local/bin"
mkdir -p "$applications" "$bin_dir"
staging="$(mktemp -d -- "$applications/.qq-install.XXXXXX")"
trap 'rm -rf -- "$staging"' EXIT
install -m 0755 "$source_file" "$staging/QQ.AppImage"
(cd "$staging" && ./QQ.AppImage --appimage-extract >/dev/null)
[[ -x "$staging/squashfs-root/AppRun" && -x "$staging/squashfs-root/qq" &&
   -s "$staging/squashfs-root/qq.png" ]] || die 'Invalid extracted QQ application.'
install -m 0755 "$project_dir/scripts/qq" "$project_dir/scripts/qq-show" "$staging"
check_icon "$staging/squashfs-root/qq.png"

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
mv -- "$staging/QQ.AppImage" "$applications/QQ.AppImage"
mv -- "$staging/squashfs-root" "$applications/QQ"
mv -- "$staging/qq" "$staging/qq-show" "$bin_dir"
write_launcher qq
printf 'QQ installed. Open QQ from the application menu or run qq. Backups: %s\n' "$backup_dir"
