#!/usr/bin/env bash
set -Eeuo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$project_dir/scripts/apps.sh"
source "$project_dir/scripts/menu.sh"
source "$project_dir/scripts/clash-club.sh"
source "$project_dir/scripts/vscode.sh"

usage() {
  cat <<'HELP'
用法：bash install.sh [--list | --check | --export | --repair-menu | --wechat-only | --qq-only]
                     [--repair-vscode-transparency]
                     [--clash-club-only | --diagnose-clash-club]
                     [--disable ID,ID] [--enable ID,ID]
默认安装所有启用的软件。修改 disabled-apps.txt 可长期禁用，命令行选项只影响本次运行。
--list         查看软件 ID 和启用状态
--check        仅检查启用项的安装包
--export       在源电脑校验快照，生成可直接带到目标机的 manjaro-app-bootstrap.run
--repair-menu  仅重建已安装应用的菜单入口，不安装软件
--repair-vscode-transparency  修复项目已安装的 VS Code 透明运行时路径
--clash-club-only      只安装或更新 Clash Club，可与 --check 一起使用
--diagnose-clash-club  检查已安装的 Concord 和 TUN 权限，不修改系统
HELP
}

mode=install
clash_club_only=0
selection_changed=0
load_selection
while (( $# )); do
  case "$1" in
    --help|-h) usage; exit 0 ;;
    --clash-club-only) clash_club_only=1 ;;
    --list|--check|--export|--repair-menu|--repair-vscode-transparency|--wechat-only|--qq-only|--diagnose-clash-club)
      [[ $mode == install ]] || die '一次只能选择一种运行模式。'
      mode="${1#--}" ;;
    --disable|--enable)
      selection_changed=1
      [[ $# -ge 2 ]] || die "$1 需要软件 ID"
      if [[ $1 == --disable ]]; then set_selection 1 "$2"; else set_selection 0 "$2"; fi
      shift ;;
    *) usage >&2; die "未知参数：$1" ;;
  esac
  shift
done

if [[ $mode == export ]] && (( selection_changed )); then
  die '导出时请在 disabled-apps.txt 设置选择，确保目标机与打包内容一致。'
fi
if (( clash_club_only )) && [[ $mode != install && $mode != check ]]; then
  die '--clash-club-only 只可与 --check 一起使用。'
fi
if [[ $mode == diagnose-clash-club ]]; then diagnose_clash_club; exit 0; fi
if [[ $mode == list ]]; then list_apps; exit 0; fi
stamp="$(date +%Y%m%d-%H%M%S)-$$"
backup_dir="$HOME/.local/share/manjaro-app-bootstrap/backups/$stamp"
if [[ $mode != check ]]; then
  [[ $EUID -ne 0 ]] || die 'Run as your desktop user, without sudo.'
fi
if [[ $mode == repair-menu ]]; then repair_menu; exit 0; fi
if [[ $mode == repair-vscode-transparency ]]; then
  enabled vscode || die 'vscode 已禁用，添加 --enable vscode 可临时启用。'
  repair_vscode_transparency
  exit 0
fi

assets="$project_dir/assets"
check_bundle() (
  local file checksum failed=0
  for file in "$@"; do
    if [[ ! -f $assets/$file || -L $assets/$file || ! -r $assets/$file ]]; then
      printf '缺少文件或不是可读的普通文件：assets/%s\n' "$file" >&2
      failed=1
      continue
    fi
    checksum="$(awk -v file="$file" 'NF==2 && $2==file {print $1}' "$assets/SHA256SUMS" 2>/dev/null || true)"
    if [[ ! $checksum =~ ^[0-9a-f]{64}$ ]]; then
      printf '缺少或无效的 SHA-256 校验值：%s\n' "$file" >&2
      failed=1
    elif ! (cd "$assets" && printf '%s  %s\n' "$checksum" "$file" | sha256sum --check -); then
      failed=1
    fi
  done
  if (( failed )); then
    cat >&2 <<'HELP'
安装前检查未通过。Git 只保存校验清单，不包含应用安装包或个人配置。
在有完整快照的源电脑运行 bash install.sh --export，将生成的 manjaro-app-bootstrap.run 复制到目标机。
在目标机进入该文件所在目录，运行 bash manjaro-app-bootstrap.run。
也可直接复制源电脑完整的 assets/ 目录后重试。仅修复已迁移的 VS Code 透明效果可运行 bash install.sh --repair-vscode-transparency。
HELP
    exit 1
  fi
)

if (( clash_club_only )); then
  enabled clash-club || die 'clash-club 已禁用，添加 --enable clash-club 可临时启用。'
  check_bundle "$clash_club_package"
  check_clash_club_package "$assets/$clash_club_package"
  if [[ $mode == check ]]; then exit 0; fi
fi

if [[ $mode == *-only ]]; then
  app="${mode%-only}"
  enabled "$app" || die "$app 已禁用，添加 --enable $app 可临时启用。"
  check_bundle "${appimages[$app]}"
  if [[ $app == wechat ]]; then check_icon "$project_dir/icons/wechat.png"; fi
  (source "$project_dir/scripts/install-$app.sh")
  refresh_menu
  exit 0
fi

if (( ! clash_club_only )); then
  list_apps
  select_assets
  check_bundle "${bundle_files[@]}"
  if enabled clash-club; then check_clash_club_package "$assets/$clash_club_package"; fi
  if enabled vscode; then check_vscode_transparency_bundle "$assets/vscode.tar.gz" "$assets/config.tar.gz"; fi
  for app in "${archives[@]}"; do
    enabled "$app" || continue
    archive="$assets/$app.tar.gz"
    files=("${executables[$app]}")
    if [[ -n ${packaged_icons[$app]:-} ]]; then
      files+=("${packaged_icons[$app]}")
    else
      check_icon "$project_dir/icons/$app.png"
    fi
    tar -tzf "$archive" "${files[@]/#/.\/}" >/dev/null
  done
  if enabled wechat; then check_icon "$project_dir/icons/wechat.png"; fi
  if (( ${#config_paths[@]} )); then tar -tzf "$assets/config.tar.gz" >/dev/null; fi
  if [[ $mode == export ]]; then
    source "$project_dir/scripts/export-installer.sh"
    export_installer
    exit 0
  fi
  if [[ $mode == check ]]; then
    printf 'Bundle checks passed; installation was not executed.\n'
    exit 0
  fi
fi
[[ $(uname -m) == x86_64 ]] || die 'Requires x86_64.'
command -v pacman >/dev/null || die 'Requires Manjaro.'
branch="$(pacman-mirrors -G 2>/dev/null || true)"
case "$branch" in stable|testing|unstable) ;; *) die 'Requires a configured Manjaro branch.' ;; esac
if (( clash_club_only )); then
  install_clash_club
  refresh_menu
  exit 0
fi
dependencies=(alsa-lib gtk3 gtk4 glib2 libcups libxss libxtst nss ttf-liberation libcap xdg-utils
  libnotify at-spi2-core util-linux-libs libsecret wl-clipboard dbus
  e2fsprogs expat keyutils libbsd libxkbfile gnupg gcc-libs lsof
  shared-mime-info libxcrypt-compat desktop-file-utils gdk-pixbuf2)
if enabled fcitx5; then
  dependencies+=(fcitx5 fcitx5-chinese-addons fcitx5-configtool fcitx5-gtk fcitx5-qt fcitx5-rime)
fi
if enabled wechat; then dependencies+=(fuse2); fi
if enabled wechat || enabled qq; then dependencies+=(xdotool xorg-xprop python util-linux); fi
printf 'Installing dependencies (network required)\n'
sudo -v
sudo pacman -Syu --needed --noconfirm "${dependencies[@]}"
mkdir -p "$HOME/.local/bin" "$backup_dir"
backup() {
  local target="$1" relative="$2"
  if [[ -e "$target" || -L "$target" ]]; then
    mkdir -p "$backup_dir/$(dirname "$relative")"
    mv -- "$target" "$backup_dir/$relative"
  fi
}
for app in "${archives[@]}"; do
  enabled "$app" || continue
  target="$install_root/$app"
  printf 'Installing %s\n' "${names[$app]}"
  if sudo test -e "$target"; then sudo mv -- "$target" "$target.backup-$stamp"; fi
  sudo mkdir -p "$target"
  sudo tar --no-same-owner --same-permissions -xzf "$assets/$app.tar.gz" -C "$target"
  if [[ $app == vscode ]]; then repair_vscode_transparency; fi
  if sudo test -f "$target/chrome-sandbox"; then sudo chmod 4755 "$target/chrome-sandbox"; fi
  write_launcher "$app"
  wrapper="$HOME/.local/bin/${commands[$app]}"
  backup "$wrapper" "bin/${commands[$app]}"
  printf '#!/usr/bin/env bash\nexec "%s/%s" "$@"\n' "$target" "${executables[$app]}" > "$wrapper"
  chmod 755 "$wrapper"
done
if enabled clash-club; then install_clash_club; fi
if (( ${#config_paths[@]} )); then
  staging="$(mktemp -d)"
  trap 'rm -rf -- "$staging"' EXIT
  tar -xzf "$assets/config.tar.gz" -C "$staging"
  for path in "${config_paths[@]}"; do
    [[ -e "$staging/$path" ]] || continue
    while IFS= read -r -d '' source_file; do
      relative="${source_file#"$staging/"}"
      backup "$HOME/$relative" "config/$relative"
      mkdir -p "$HOME/$(dirname "$relative")"
      cp -a -- "$source_file" "$HOME/$relative"
    done < <(find "$staging/$path" -type f -print0)
  done
fi
if enabled fcitx5; then
  mkdir -p "$HOME/.config/environment.d"
  backup "$HOME/.config/environment.d/fcitx5.conf" config/environment.d/fcitx5.conf
  printf 'GTK_IM_MODULE=fcitx\nQT_IM_MODULE=fcitx\nXMODIFIERS=@im=fcitx\nSDL_IM_MODULE=fcitx\n' > "$HOME/.config/environment.d/fcitx5.conf"
fi
if enabled wechat; then (source "$project_dir/scripts/install-wechat.sh"); fi
if enabled qq; then (source "$project_dir/scripts/install-qq.sh"); fi
refresh_menu
printf 'Done. Log out and back in. Backups: %s\n' "$backup_dir"
printf 'Open applications from the menu; CLI launchers are in ~/.local/bin.\n'
