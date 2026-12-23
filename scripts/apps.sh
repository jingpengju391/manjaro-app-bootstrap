# Shared by install.sh and pack-local.sh.
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

archives=(chrome clash-party vscode typora termius chatgpt)
apps=(fcitx5 chrome clash-party clash-club vscode typora termius chatgpt wechat qq)
declare -A names=(
  [fcitx5]='Fcitx5 中文/Rime' [chrome]='Google Chrome' [clash-party]='Clash Party'
  [clash-club]='Clash Club' [vscode]='Visual Studio Code' [typora]=Typora
  [termius]='Termius 中文版' [chatgpt]=ChatGPT [wechat]=微信 [qq]=QQ
)
declare -A appimages=([wechat]=WeChatLinux_x86_64.AppImage [qq]=QQ.AppImage)
declare -A disabled=()
enabled() { [[ ${disabled[$1]:-0} == 0 ]]; }

set_selection() {
  local state="$1" ids="$2" id
  local -a items
  [[ $ids =~ ^[a-z0-9-]+(,[a-z0-9-]+)*$ ]] || die "无效的软件列表：$ids"
  IFS=, read -ra items <<< "$ids"
  for id in "${items[@]}"; do
    [[ -n ${names[$id]:-} ]] || die "未知软件：$id，请用 bash install.sh --list 查看 ID。"
    disabled[$id]="$state"
  done
}

load_selection() {
  local line
  [[ -r "$project_dir/disabled-apps.txt" ]] || die 'Missing disabled-apps.txt'
  while IFS= read -r line || [[ -n $line ]]; do
    line="${line%%#*}"
    [[ $line =~ ^[[:space:]]*$ ]] && continue
    [[ $line =~ ^[[:space:]]*([a-z0-9-]+)[[:space:]]*$ ]] || die "disabled-apps.txt 每行填写一个 ID：$line"
    set_selection 1 "${BASH_REMATCH[1]}"
  done < "$project_dir/disabled-apps.txt"
}

list_apps() {
  local id status
  for id in "${apps[@]}"; do
    if enabled "$id"; then status=启用; else status=禁用; fi
    printf '%-12s %s  %s\n' "$id" "$status" "${names[$id]}"
  done
}

select_assets() {
  local id
  bundle_files=()
  config_paths=()
  for id in "${archives[@]}"; do
    if enabled "$id"; then bundle_files+=("$id.tar.gz"); fi
  done
  if enabled clash-club; then bundle_files+=("$clash_club_package"); fi
  for id in wechat qq; do
    if enabled "$id"; then bundle_files+=("${appimages[$id]}"); fi
  done
  if enabled fcitx5; then config_paths+=(.config/fcitx5 .local/share/fcitx5); fi
  if enabled vscode; then
    config_paths+=(.config/Code/User/settings.json .config/Code/User/keybindings.json .config/Code/User/snippets .vscode/extensions)
  fi
  if enabled typora; then config_paths+=(.config/Typora/themes .config/Typora/conf/conf.user.json); fi
  if (( ${#config_paths[@]} )); then bundle_files+=(config.tar.gz); fi
  (( ${#bundle_files[@]} )) || die '所有软件都已禁用，没有需要处理的项目。'
  bundle_files+=(manifest.txt)
}
