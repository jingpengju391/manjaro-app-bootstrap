#!/usr/bin/env bash
set -Eeuo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
assets="$project_dir/assets"
apps=(chrome clash-party clash-club vscode typora termius chatgpt)
clash_club_source="${CLASH_CLUB_SOURCE:-$HOME/Documents/workspaces/clash-club-nsh/dist/native/Clash Club}"
sources=(/opt/google/chrome '/opt/Clash Party' "$clash_club_source" /usr/share/code "$HOME/Applications/typora" "$HOME/.local/opt/termius-zh" /opt/chatgpt)
wechat_source="$HOME/Applications/WeChatLinux_x86_64.AppImage"
qq_source="$HOME/Applications/QQ.AppImage"
[[ -f "$wechat_source" ]] || { printf 'Missing source: %s\n' "$wechat_source" >&2; exit 1; }
[[ -f "$qq_source" ]] || { printf 'Missing source: %s\n' "$qq_source" >&2; exit 1; }
for source_dir in "${sources[@]}"; do
  [[ -d "$source_dir" ]] || { printf 'Missing source: %s\n' "$source_dir" >&2; exit 1; }
done
mkdir -p "$assets"
cp -L -- "$wechat_source" "$assets/WeChatLinux_x86_64.AppImage.tmp"
mv -f -- "$assets/WeChatLinux_x86_64.AppImage.tmp" "$assets/WeChatLinux_x86_64.AppImage"
cp -L -- "$qq_source" "$assets/QQ.AppImage.tmp"
mv -f -- "$assets/QQ.AppImage.tmp" "$assets/QQ.AppImage"
for i in "${!apps[@]}"; do
  printf 'Packing %s from %s\n' "${apps[i]}" "${sources[i]}"
  tar -czf "$assets/${apps[i]}.tar.gz.tmp" --exclude='*.bak' -C "${sources[i]}" .
  mv "$assets/${apps[i]}.tar.gz.tmp" "$assets/${apps[i]}.tar.gz"
done
config_paths=(.config/fcitx5 .local/share/fcitx5 .config/Code/User/settings.json .config/Code/User/keybindings.json .config/Code/User/snippets .vscode/extensions .config/Typora/themes .config/Typora/conf/conf.user.json)
existing=()
for item in "${config_paths[@]}"; do
  [[ ! -e "$HOME/$item" ]] || existing+=("$item")
done
tar -czf "$assets/config.tar.gz.tmp" --exclude='*.backup*' -C "$HOME" "${existing[@]}"
mv "$assets/config.tar.gz.tmp" "$assets/config.tar.gz"
{
  printf 'Snapshot: %s\nArchitecture: %s\n' "$(date -Iseconds)" "$(uname -m)"
  pacman -Q fcitx5 google-chrome mihomo-party visual-studio-code-bin termius
  printf 'Termius program: %s/.local/opt/termius-zh\nChatGPT program: /opt/chatgpt\n' "$HOME"
  printf 'Clash Club program: %s\n' "$clash_club_source"
  printf 'WeChat program: %s\n' "$wechat_source"
  printf 'QQ program: %s\n' "$qq_source"
} > "$assets/manifest.txt"
(cd "$assets" && sha256sum chrome.tar.gz clash-party.tar.gz clash-club.tar.gz vscode.tar.gz typora.tar.gz termius.tar.gz chatgpt.tar.gz config.tar.gz WeChatLinux_x86_64.AppImage QQ.AppImage manifest.txt > SHA256SUMS)
printf 'Bundle ready: %s\n' "$project_dir"
