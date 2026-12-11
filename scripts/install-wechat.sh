#!/usr/bin/env bash
set -Eeuo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
[[ $EUID -ne 0 ]] || die 'Run as your desktop user, without sudo.'
[[ $(uname -m) == x86_64 ]] || die 'Requires x86_64.'
command -v pacman >/dev/null || die 'Requires pacman.'
source_file="$project_dir/assets/WeChatLinux_x86_64.AppImage"
[[ -f "$source_file" && ! -L "$source_file" ]] || die 'Missing bundled WeChat AppImage.'
checksum="$(grep -E '^[0-9a-f]{64}  WeChatLinux_x86_64[.]AppImage$' "$project_dir/assets/SHA256SUMS")"
[[ -n "$checksum" ]] || die 'Missing WeChat checksum.'
(cd "$project_dir/assets" && printf '%s\n' "$checksum" | sha256sum --check -)
dependencies=(fuse2 gtk3 python xdotool xorg-xprop)
if ! pacman -Q "${dependencies[@]}" >/dev/null 2>&1; then
  sudo pacman -Syu --needed --noconfirm "${dependencies[@]}"
fi
stamp="$(date +%Y%m%d-%H%M%S)-$$"
backup_dir="$HOME/.local/share/manjaro-app-bootstrap/backups/wechat-$stamp"
target="$HOME/Applications/WeChatLinux_x86_64.AppImage"
desktop_dir="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
mkdir -p "$HOME/Applications" "$HOME/.local/bin" "$desktop_dir" "$backup_dir"
backup() {
  if [[ -e "$1" || -L "$1" ]]; then mv -- "$1" "$backup_dir/$2"; fi
}
backup "$target" WeChatLinux_x86_64.AppImage
install -m 0755 "$source_file" "$target"
backup "$HOME/.local/bin/wechat" wechat
printf '#!/usr/bin/env bash\nexec env GTK_IM_MODULE=fcitx QT_IM_MODULE=fcitx XMODIFIERS=@im=fcitx "$HOME/Applications/WeChatLinux_x86_64.AppImage" "$@"\n' > "$HOME/.local/bin/wechat"
chmod 755 "$HOME/.local/bin/wechat"
backup "$HOME/.local/bin/wechat-show" wechat-show
install -m 0755 "$project_dir/scripts/wechat-show" "$HOME/.local/bin/wechat-show"
backup "$desktop_dir/wechat.desktop" wechat.desktop
printf '[Desktop Entry]\nType=Application\nName=WeChat\nName[zh_CN]=微信\nExec=env GTK_IM_MODULE=fcitx QT_IM_MODULE=fcitx XMODIFIERS=@im=fcitx "%s" %%U\nIcon=applications-internet\nTerminal=false\nCategories=Network;InstantMessaging;\n' "$target" > "$desktop_dir/wechat.desktop"
if command -v update-desktop-database >/dev/null; then update-desktop-database "$desktop_dir"; fi
printf 'WeChat installed. Open 微信 / WeChat from the application menu. Backups: %s\n' "$backup_dir"
