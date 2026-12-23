#!/usr/bin/env bash
set -Eeuo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$project_dir/scripts/apps.sh"
source "$project_dir/scripts/menu.sh"
source "$project_dir/scripts/clash-club.sh"
source "$project_dir/scripts/vscode.sh"
load_selection
if (( $# )); then
  case "$1" in
    --disable|--enable) [[ $# -ge 2 ]] || die "$1 需要软件 ID"; state=1; [[ $1 == --disable ]] || state=0; set_selection "$state" "$2" ;;
    *) die 'Usage: bash scripts/pack-local.sh [--disable|--enable ID,ID]' ;;
  esac
  shift 2
  (( $# == 0 )) || die '只能提供一组选项。'
fi
select_assets
assets="$project_dir/assets"
clash_club_source="${CLASH_CLUB_PROJECT:-$HOME/Documents/workspaces/clash-club-nsh}"
declare -A sources=(
  [chrome]=/opt/google/chrome [clash-party]='/opt/Clash Party' [clash-club]="$clash_club_source"
  [vscode]=/usr/share/code [typora]="$HOME/Applications/typora"
  [termius]="$HOME/.local/opt/termius-zh" [chatgpt]=/opt/chatgpt
  [wechat]="$HOME/Applications/WeChatLinux_x86_64.AppImage" [qq]="$HOME/Applications/QQ.AppImage"
)
mkdir -p "$assets" "$project_dir/icons"
declare -a icon_ids=() icon_files=()
for id in "${archives[@]}"; do
  enabled "$id" || continue
  source_dir="${sources[$id]}"
  [[ -d $source_dir ]] || die "Missing source: $source_dir"
  [[ -x "$source_dir/${executables[$id]}" ]] || die "Missing executable: $source_dir/${executables[$id]}"
  if [[ $id == vscode ]]; then check_vscode_transparency_source "$source_dir"; fi
  if [[ -n ${packaged_icons[$id]:-} ]]; then
    [[ -s "$source_dir/${packaged_icons[$id]}" ]] || die "Missing icon in $source_dir"
  else
    icon="$project_dir/icons/$id.png"
    case "$id" in
      chrome) icon=/usr/share/icons/hicolor/256x256/apps/google-chrome.png ;;
      clash-party) icon=/usr/share/icons/hicolor/512x512/apps/mihomo-party.png ;;
      termius) icon="$source_dir/resources/app/icons/icon.png" ;;
      chatgpt) icon="$source_dir/resources/icon-chatgpt.png" ;;
    esac
    [[ -s $icon ]] || die "Missing icon source: $icon"
    icon_ids+=("$id")
    icon_files+=("$icon")
  fi
done
for id in wechat qq; do
  enabled "$id" || continue
  [[ -f "${sources[$id]}" ]] || die "Missing source: ${sources[$id]}"
done
if enabled wechat; then
  wechat_offset="$("${sources[wechat]}" --appimage-offset)"
  unsquashfs -o "$wechat_offset" -cat "${sources[wechat]}" wechat.png > "$project_dir/icons/wechat.png.tmp"
  mv -f -- "$project_dir/icons/wechat.png.tmp" "$project_dir/icons/wechat.png"
  icon_ids+=(wechat)
  icon_files+=("$project_dir/icons/wechat.png")
fi
# Gather all source validation before replacing any existing bundle.
for id in "${archives[@]}"; do
  enabled "$id" || continue
  tar -czf "$assets/$id.tar.gz.tmp" --exclude='*.bak' -C "${sources[$id]}" .
done
if enabled qq; then
  cp -L -- "${sources[qq]}" "$assets/QQ.AppImage.tmp"
fi
if enabled wechat; then
  cp -L -- "${sources[wechat]}" "$assets/WeChatLinux_x86_64.AppImage.tmp"
fi
if (( ${#config_paths[@]} )); then
  existing=()
  for item in "${config_paths[@]}"; do
    [[ ! -e "$HOME/$item" ]] || existing+=("$item")
  done
  if (( ${#existing[@]} )); then
    tar -czf "$assets/config.tar.gz.tmp" --exclude='*.backup*' -C "$HOME" "${existing[@]}"
  else
    tar -czf "$assets/config.tar.gz.tmp" --files-from /dev/null
  fi
fi
if enabled clash-club; then
  bash "$project_dir/scripts/pack-clash-club.sh" --enable clash-club
fi
# Refresh project-level icons after packaging sources succeeds.
for i in "${!icon_ids[@]}"; do
  cp -- "${icon_files[i]}" "$project_dir/icons/${icon_ids[i]}.png.tmp"
  mv -f -- "$project_dir/icons/${icon_ids[i]}.png.tmp" "$project_dir/icons/${icon_ids[i]}.png"
done
for id in "${archives[@]}"; do
  enabled "$id" && mv -f -- "$assets/$id.tar.gz.tmp" "$assets/$id.tar.gz"
done
for id in wechat qq; do
  enabled "$id" && mv -f -- "$assets/${appimages[$id]}.tmp" "$assets/${appimages[$id]}"
done
if (( ${#config_paths[@]} )); then mv -f -- "$assets/config.tar.gz.tmp" "$assets/config.tar.gz"; fi

# Write the selection file atomically, retaining command-line overrides.
disabled_tmp="$(mktemp "$project_dir/.disabled-apps.XXXXXX")"
for id in "${apps[@]}"; do enabled "$id" || printf '%s\n' "$id" >> "$disabled_tmp"; done
mv -f -- "$disabled_tmp" "$project_dir/disabled-apps.txt"
manifest_tmp="$assets/manifest.txt.tmp"
{
  printf 'Snapshot: %s\nArchitecture: %s\n' "$(date -Iseconds)" "$(uname -m)"
  for id in "${apps[@]}"; do
    if enabled "$id"; then printf '%s: %s\n' "${names[$id]}" "${sources[$id]:-system}"; else printf '%s: disabled\n' "${names[$id]}"; fi
  done
} > "$manifest_tmp"
mv -f -- "$manifest_tmp" "$assets/manifest.txt"
(cd "$assets" && sha256sum "${bundle_files[@]}" > SHA256SUMS.tmp)
mv -f -- "$assets/SHA256SUMS.tmp" "$assets/SHA256SUMS"
printf 'Bundle ready for enabled applications: %s\n' "$project_dir"
