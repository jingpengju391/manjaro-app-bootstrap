# User launchers for both fresh installs and --repair-menu.
install_root=/opt/manjaro-app-bootstrap
desktop_dir="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
icon_dir="${XDG_DATA_HOME:-$HOME/.local/share}/manjaro-app-bootstrap/icons"
declare -A executables=(
  [chrome]=google-chrome [clash-party]=mihomo-party
  [vscode]=bin/code [typora]=Typora [termius]=termius-app [chatgpt]=ChatGPT
)
declare -A commands=(
  [chrome]=google-chrome [clash-party]=mihomo-party
  [vscode]=code [typora]=typora [termius]=termius [chatgpt]=chatgpt
)
# Other programs use a PNG shipped separately in icons/.
declare -A packaged_icons=(
  [vscode]=resources/app/resources/linux/code.png
  [typora]=resources/assets/icon/icon_512x512.png [termius]=resources/app/icons/icon.png
  [chatgpt]=resources/icon-chatgpt.png [qq]=qq.png
)
declare -A categories=(
  [chrome]='Network;WebBrowser;' [clash-party]='Network;'
  [vscode]='Development;IDE;TextEditor;' [typora]='Office;WordProcessor;'
  [termius]='System;TerminalEmulator;' [chatgpt]='Utility;'
  [wechat]='Network;InstantMessaging;' [qq]='Network;InstantMessaging;'
)

desktop_escape() {
  local value="$1"
  value="${value//\\/\\\\}"
  value="${value// /\\s}"
  printf '%s' "$value"
}

check_icon() {
  [[ -f $1 && -s $1 && -r $1 ]] || die "找不到菜单图标：$1"
  if command -v gdk-pixbuf-csource >/dev/null; then
    gdk-pixbuf-csource "$1" >/dev/null || die "菜单图标无法读取：$1"
  fi
}

write_launcher() {
  local id="$1" target="$install_root/$1"
  local filename="${id}.desktop"
  local program icon desktop temp try_exec
  case "$id" in
    chrome) filename=google-chrome.desktop ;;
    clash-party) filename=mihomo-party.desktop ;;
    vscode) filename=code.desktop ;;
  esac
  case "$id" in
    wechat) filename=wechat.desktop; program="$HOME/Applications/${appimages[wechat]}" ;;
    qq) filename=qq.desktop; target="$HOME/Applications/QQ"; program="$HOME/.local/bin/qq" ;;
    *) program="$target/${executables[$id]}" ;;
  esac
  [[ -f $program && -x $program ]] || die "无法启动：$program"
  if [[ -n ${packaged_icons[$id]:-} ]]; then
    icon="$target/${packaged_icons[$id]}"
    check_icon "$icon"
  else
    # Keep the icon after the project directory or USB drive is removed.
    check_icon "$project_dir/icons/$id.png"
    icon="$icon_dir/$id.png"
    install -Dm644 "$project_dir/icons/$id.png" "$icon"
  fi
  try_exec="$(desktop_escape "$program")"
  mkdir -p "$desktop_dir"
  desktop="$desktop_dir/$filename"
  temp="$(mktemp --suffix=.desktop "$desktop_dir/.bootstrap-XXXXXX")"
  {
    printf '[Desktop Entry]\nType=Application\n'
    if [[ $id == wechat ]]; then
      printf 'Name=WeChat\nName[zh_CN]=微信\n'
      printf 'Exec=env GTK_IM_MODULE=fcitx QT_IM_MODULE=fcitx XMODIFIERS=@im=fcitx "%s" %%U\n' "$program"
    else
      printf 'Name=%s\nExec="%s" %%U\n' "${names[$id]}" "$program"
    fi
    printf 'TryExec=%s\nIcon=%s\nTerminal=false\nCategories=%s\n' "$try_exec" "$icon" "${categories[$id]}"
    case "$id" in
      chrome) printf 'StartupWMClass=Google-chrome\n' ;;
      qq) printf 'Comment=腾讯 QQ\nStartupNotify=true\nStartupWMClass=QQ\n' ;;
    esac
  } > "$temp"
  if command -v desktop-file-validate >/dev/null && ! desktop-file-validate "$temp"; then
    rm -f -- "$temp"
    die "无效的菜单入口：$filename"
  fi
  if [[ -e $desktop || -L $desktop ]]; then
    mkdir -p "$backup_dir/launchers"
    cp -a -- "$desktop" "$backup_dir/launchers/$filename"
  fi
  chmod 644 "$temp"
  mv -fT -- "$temp" "$desktop"
  printf '菜单入口：%s → %s\n' "${names[$id]}" "$desktop"
}

refresh_menu() {
  if [[ -d $desktop_dir ]] && command -v update-desktop-database >/dev/null; then
    update-desktop-database "$desktop_dir"
  fi
}

repair_menu() {
  local id count=0
  for id in "${archives[@]}" wechat qq; do
    enabled "$id" || continue
    case "$id" in
      wechat) [[ -f "$HOME/Applications/${appimages[wechat]}" ]] || continue ;;
      qq) [[ -x "$HOME/Applications/QQ/AppRun" && -x "$HOME/.local/bin/qq" ]] || continue ;;
      *) [[ -d "$install_root/$id" ]] || continue ;;
    esac
    write_launcher "$id"
    ((count+=1))
  done
  if (( count )); then refresh_menu; fi
  printf '已更新 %d 个菜单入口。请在“所有应用程序”中搜索，收藏夹保持不变。\n' "$count"
}
