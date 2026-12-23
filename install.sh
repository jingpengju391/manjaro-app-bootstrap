#!/usr/bin/env bash
set -Eeuo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
apps=(chrome clash-party clash-club vscode typora termius chatgpt)
executables=(google-chrome mihomo-party clash-club bin/code Typora termius-app ChatGPT)
names=('Google Chrome' 'Clash Party' 'Clash Club' 'Visual Studio Code' 'Typora' 'Termius 中文版' 'ChatGPT')
commands=(google-chrome mihomo-party clash-club code typora termius chatgpt)
icons=(product_logo_256.png '' icon-linux.png resources/app/resources/linux/code.png resources/assets/icon/icon_512x512.png '' resources/icon-chatgpt.png)
case "${1:-}" in
  --wechat-only) exec bash "$project_dir/scripts/install-wechat.sh" ;;
  --qq-only) exec bash "$project_dir/scripts/install-qq.sh" ;;
  ''|--check) ;;
  *) die 'Usage: bash install.sh [--check | --wechat-only | --qq-only]' ;;
esac
[[ -f "$project_dir/assets/WeChatLinux_x86_64.AppImage" && ! -L "$project_dir/assets/WeChatLinux_x86_64.AppImage" ]] || die 'Missing bundled WeChat AppImage (must be a regular file).'
[[ -f "$project_dir/assets/QQ.AppImage" && ! -L "$project_dir/assets/QQ.AppImage" ]] || die 'Missing bundled QQ AppImage (must be a regular file).'
[[ -f "$project_dir/assets/SHA256SUMS" ]] || die 'Run scripts/pack-local.sh on the source computer first.'
(cd "$project_dir/assets" && sha256sum --check SHA256SUMS)
clash_club_extract=()
for i in "${!apps[@]}"; do
  archive="$project_dir/assets/${apps[i]}.tar.gz"
  if [[ ${apps[i]} == clash-club ]]; then
    # Native releases include a parent directory. pack-local.sh archives its contents.
    prefix=.
    if tar -tzf "$archive" 'Clash Club/clash-club' >/dev/null 2>&1; then
      prefix='Clash Club'
      clash_club_extract=(--strip-components=1 "$prefix/")
    fi
    tar -tzf "$archive" "$prefix/${executables[i]}" "$prefix/resources/sidecar/concord" >/dev/null
  else
    tar -tzf "$archive" "./${executables[i]}" >/dev/null
  fi
done
tar -tzf "$project_dir/assets/config.tar.gz" >/dev/null
if [[ ${1:-} == --check ]]; then
  printf 'Bundle checks passed; installation was not executed.\n'
  exit 0
fi
[[ $EUID -ne 0 ]] || die 'Run as your desktop user, without sudo.'
[[ $(uname -m) == x86_64 ]] || die 'Requires x86_64.'
command -v pacman >/dev/null || die 'Requires Manjaro.'
branch="$(pacman-mirrors -G 2>/dev/null || true)"
case "$branch" in stable|testing|unstable) ;; *) die 'Requires a configured Manjaro branch.' ;; esac
printf 'Installing input methods and dependencies (network required)\n'
sudo -v
sudo pacman -Syu --needed --noconfirm \
  fcitx5 fcitx5-chinese-addons fcitx5-configtool fcitx5-gtk fcitx5-qt fcitx5-rime \
  alsa-lib gtk3 gtk4 glib2 libcups libxss libxtst nss ttf-liberation libcap xdg-utils \
  libnotify at-spi2-core util-linux-libs libsecret wl-clipboard dbus \
  e2fsprogs expat keyutils libbsd libxkbfile gnupg gcc-libs lsof \
  shared-mime-info libxcrypt-compat fuse2 xdotool xorg-xprop python util-linux
stamp="$(date +%Y%m%d-%H%M%S)-$$"
install_root=/opt/manjaro-app-bootstrap
desktop_dir="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
backup_dir="$HOME/.local/share/manjaro-app-bootstrap/backups/$stamp"
mkdir -p "$desktop_dir" "$HOME/.local/bin" "$backup_dir"
sudo mkdir -p "$install_root"
backup() {
  local target="$1" relative="$2"
  if [[ -e "$target" || -L "$target" ]]; then
    mkdir -p "$backup_dir/$(dirname "$relative")"
    mv -- "$target" "$backup_dir/$relative"
  fi
}
for i in "${!apps[@]}"; do
  app="${apps[i]}"
  target="$install_root/$app"
  printf 'Installing %s\n' "${names[i]}"
  if sudo test -e "$target"; then sudo mv -- "$target" "$target.backup-$stamp"; fi
  sudo mkdir -p "$target"
  extract_args=()
  if [[ $app == clash-club ]]; then extract_args=("${clash_club_extract[@]}"); fi
  sudo tar --no-same-owner --same-permissions -xzf "$project_dir/assets/$app.tar.gz" -C "$target" "${extract_args[@]}"
  if sudo test -f "$target/chrome-sandbox"; then sudo chmod 4755 "$target/chrome-sandbox"; fi
  if [[ $app == clash-club ]]; then
    sudo setcap cap_net_admin,cap_net_raw+ep "$target/resources/sidecar/concord"
  fi
  desktop="$desktop_dir/bootstrap-$app.desktop"
  backup "$desktop" "launchers/bootstrap-$app.desktop"
  icon=applications-other
  if [[ -n ${icons[i]} && -f "$target/${icons[i]}" ]]; then icon="$target/${icons[i]}"; fi
  printf '[Desktop Entry]\nType=Application\nName=%s\nExec="%s/%s" %%U\nIcon=%s\nTerminal=false\nCategories=Utility;\n' \
    "${names[i]}" "$target" "${executables[i]}" "$icon" > "$desktop"
  wrapper="$HOME/.local/bin/${commands[i]}"
  backup "$wrapper" "bin/${commands[i]}"
  printf '#!/usr/bin/env bash\nexec "%s/%s" "$@"\n' "$target" "${executables[i]}" > "$wrapper"
  chmod 755 "$wrapper"
done
staging="$(mktemp -d)"
trap 'rm -rf -- "$staging"' EXIT
tar -xzf "$project_dir/assets/config.tar.gz" -C "$staging"
while IFS= read -r -d '' source_file; do
  relative="${source_file#"$staging/"}"
  backup "$HOME/$relative" "config/$relative"
  mkdir -p "$HOME/$(dirname "$relative")"
  cp -a -- "$source_file" "$HOME/$relative"
done < <(find "$staging" -type f -print0)
mkdir -p "$HOME/.config/environment.d"
backup "$HOME/.config/environment.d/fcitx5.conf" config/environment.d/fcitx5.conf
printf 'GTK_IM_MODULE=fcitx\nQT_IM_MODULE=fcitx\nXMODIFIERS=@im=fcitx\nSDL_IM_MODULE=fcitx\n' > "$HOME/.config/environment.d/fcitx5.conf"
bash "$project_dir/scripts/install-wechat.sh"
bash "$project_dir/scripts/install-qq.sh"
if command -v update-desktop-database >/dev/null; then update-desktop-database "$desktop_dir"; fi
printf 'Done. Log out and back in. Backups: %s\n' "$backup_dir"
printf 'Open applications from the menu; CLI launchers are in ~/.local/bin.\n'
