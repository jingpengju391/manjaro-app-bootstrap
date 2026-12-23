# Native pacman package (built from clash-club-nsh).
clash_club_package=clash-club.pkg.tar.zst
clash_club_core=/usr/lib/clash-club/resources/sidecar/concord
clash_club_caps=cap_net_admin,cap_net_raw=ep

check_clash_club_package() {
  local package="$1" entries metadata member
  entries="$(bsdtar -tf "$package")"
  metadata="$(bsdtar -xOf "$package" .PKGINFO)"
  grep -Fxq 'pkgname = clash-club' <<< "$metadata" || die "安装包不是 Clash Club：$package"
  grep -Fxq 'arch = x86_64' <<< "$metadata" || die "Clash Club 安装包需要 x86_64：$package"
  for member in .INSTALL usr/bin/clash-club usr/lib/clash-club/clash-club \
    "${clash_club_core#/}" usr/lib/clash-club/clash-helper \
    usr/lib/systemd/system/clash-helper.service usr/share/libalpm/hooks/clash-helper.hook \
    usr/share/applications/clash-club.desktop; do
    grep -Fxq "$member" <<< "$entries" || die "Clash Club 安装包缺少 $member"
  done
}

check_linux_tun_device() {
  local device="${1:-/dev/net/tun}" kernel
  if [[ -c $device ]]; then
    if { : <> "$device"; } 2>/dev/null; then
      printf '当前用户可以打开 %s。\n' "$device"
      return 0
    fi
    printf '存在 %s，但当前用户无法打开。请检查设备权限和运行环境。\n' "$device" >&2
    ls -l -- "$device" >&2
    if [[ ! -e /sys/class/misc/tun/dev ]]; then
      printf '%s\n' '内核尚未注册 TUN 设备。可以尝试 sudo modprobe tun。' >&2
    fi
    return 1
  fi
  printf '%s 不存在或不是字符设备。\n' "$device" >&2
  kernel="$(uname -r)"
  if [[ ! -d /usr/lib/modules/$kernel && ! -e /sys/class/misc/tun/dev ]]; then
    printf '找不到正在运行的内核 %s 的模块目录。若刚升级内核，请先重启。\n' "$kernel" >&2
  elif [[ -e /sys/class/misc/tun/dev ]]; then
    printf '%s\n' '内核已注册 TUN，当前环境没有提供设备节点。请检查 /dev 或容器的设备配置。' >&2
  else
    printf '%s\n' '可以尝试 sudo modprobe tun，加载后再检查 /dev/net/tun。' >&2
  fi
  return 1
}

check_clash_club_tun() {
  local core="${1:-$clash_club_core}" options caps status=0
  if [[ -n ${CLASH_CLUB_RESOURCES:-} ]]; then
    printf '当前终端设置了 CLASH_CLUB_RESOURCES=%s\n' "$CLASH_CLUB_RESOURCES"
    if [[ $# == 0 ]]; then core="$CLASH_CLUB_RESOURCES/sidecar/concord"; fi
  fi
  if [[ ! -x $core ]]; then
    printf '无法执行 Concord：%s\n' "$core" >&2
    return 1
  fi
  caps="$(getcap "$core")"
  if [[ $caps != "$core $clash_club_caps" ]]; then
    printf 'Concord 文件权限异常：%s\n' "${caps:-未设置网络 capabilities}" >&2
    status=1
  else
    printf '%s\n' "$caps"
  fi
  options="$(findmnt -n -o OPTIONS --target "$core")"
  case ",$options," in
    *,nosuid,*|*,noexec,*)
      printf 'Concord 所在文件系统限制了执行或 capabilities：%s\n' "$options" >&2
      status=1 ;;
  esac
  if grep -q '^NoNewPrivs:[[:space:]]*1$' /proc/self/status; then
    printf '%s\n' '当前会话启用了 NoNewPrivileges，Concord 无法通过文件取得网络权限。' >&2
    status=1
  fi
  check_linux_tun_device || status=1
  if (( status == 0 )); then
    "$core" --version || return 1
    printf '%s\n' 'Concord 执行及 TUN 权限预检通过。'
  fi
  return "$status"
}

diagnose_clash_club() {
  local pid parent gui core cap status=0 found=0 selection="$clash_club_core"
  local logs="${CLASH_CLUB_HOME:-${XDG_CONFIG_HOME:-$HOME/.config}/clash-club}/logs/core.log"
  if pacman -Q clash-club 2>/dev/null; then
    systemctl show clash-helper.service -p LoadState -p Result -p ExecMainStatus 2>/dev/null || true
  else
    printf '%s\n' '未安装 Clash Club 原生 pacman 包。'
  fi
  printf '当前终端的命令路径：%s\n' "$(command -v clash-club || printf '未找到')"
  while read -r pid parent; do
    gui="$(readlink "/proc/$parent/exe" 2>/dev/null)" || continue
    [[ $gui == */clash-club || $gui == */clash-club\ \(deleted\) ]] || continue
    IFS= read -r -d '' core < "/proc/$pid/cmdline" || continue
    [[ $core == /*/concord ]] || continue
    found=1
    selection="$core"
    printf '运行中的应用：%s\n运行中的内核：%s\n' "$gui" "$core"
    if [[ $gui != /usr/lib/clash-club/clash-club || $core != "$clash_club_core" ]]; then
      printf '%s\n' '当前进程使用旧版本或自定义内核路径，请核对启动入口。' >&2
      status=1
    fi
    cap="$(awk '/^CapEff:/ {print $2}' "/proc/$pid/status" 2>/dev/null)" || continue
    if [[ $cap =~ ^[0-9a-fA-F]{16}$ ]]; then
      if (( (16#$cap & 0x3000) == 0x3000 )); then
        printf '内核进程的 CAP_NET_ADMIN 和 CAP_NET_RAW 均已生效。\n'
      else
        printf '内核进程缺少网络权限（CapEff=%s）。若文件权限已设置，彻底退出 Clash Club 后重开。\n' "$cap" >&2
        status=1
      fi
    fi
    check_clash_club_tun "$core" || status=1
  done < <(ps -C concord -o pid=,ppid=)
  if (( ! found )); then
    printf '%s\n' '未发现由 Clash Club 启动的 Concord。以下只检查磁盘和当前会话。'
    if [[ ! -x $selection && -x /opt/manjaro-app-bootstrap/clash-club/resources/sidecar/concord ]]; then
      selection=/opt/manjaro-app-bootstrap/clash-club/resources/sidecar/concord
      printf '%s\n' '找到旧 /opt 版，请用新版安装器升级。'
    fi
    if [[ -n ${CLASH_CLUB_RESOURCES:-} ]]; then selection="$CLASH_CLUB_RESOURCES/sidecar/concord"; fi
    check_clash_club_tun "$selection" || status=1
  fi
  if [[ -r $logs ]]; then
    printf '%s\n' '最近的 TUN 日志摘要（仅显示已知错误类别，不输出订阅内容）：'
    tail -n 1500 -- "$logs" | awk '
      {
        line=tolower($0); label=""
        if (line ~ /tun adapter listening/) label="Concord 网卡已启动"
        else if (line ~ /\[tun\]/ && line ~ /resolvectl.*failed/) label="resolvectl 设置 DNS 失败"
        else if (line ~ /tun.*(fail|error|busy|denied)|(fail|error).*tun/) {
          if (line ~ /operation not permitted|permission denied/) label="系统拒绝 TUN 操作"
          else if (line ~ /resource busy|already in use|file exists/) label="TUN 设备或地址被占用"
          else if (line ~ /no such device|no such file/) label="TUN 设备不可用"
          else if (line ~ /invalid argument/) label="TUN 设备参数无效"
          else label="其他 TUN 错误，详情请看应用内核日志"
        }
        if (label != "") {
          if ($1 ~ /^[0-9-]+$/ && $2 ~ /^[0-9:]+$/) print $1, $2, label
          else print label
        }
      }' | tail -n 10
  fi
  return "$status"
}

retire_clash_club_launchers() {
  local path
  # Retire only project launchers pointing at the old tar layout.
  for path in "$desktop_dir/clash-club.desktop" "$desktop_dir/bootstrap-clash-club.desktop" \
    "$HOME/.local/bin/clash-club"; do
    if [[ -f $path ]] && grep -Eq '^(Exec=|exec )"?/opt/manjaro-app-bootstrap/clash-club/clash-club("|[[:space:]]|$)' "$path"; then
      local subdir=launchers
      if [[ $path == "$HOME/.local/bin/clash-club" ]]; then subdir=bin; fi
      mkdir -p "$backup_dir/$subdir"
      mv -- "$path" "$backup_dir/$subdir/${path##*/}"
    fi
  done
}

install_clash_club() {
  sudo pacman -U --noconfirm "$assets/$clash_club_package"
  # The package runs the helper from its install script and pacman hook.
  # Check the result because the upstream install script tolerates a service failure.
  if [[ $(getcap "$clash_club_core") != "$clash_club_core $clash_club_caps" ]]; then
    die 'Clash Club 已安装，但 clash-helper 没有为 Concord 设置权限。请检查 journalctl -u clash-helper.service -b。'
  fi
  retire_clash_club_launchers
  if [[ ! -c /dev/net/tun && ! -e /sys/class/misc/tun/dev ]]; then
    printf '%s\n' '未找到 TUN 设备，尝试加载 Linux tun 模块。'
    if ! sudo modprobe tun; then
      printf '%s\n' '无法加载 tun 模块。Clash Club 已安装，参见下面的预检结果。' >&2
    fi
  fi
  printf '%s\n' 'Clash Club 已使用原生包安装。请完全退出旧进程，再从菜单打开。'
  if ! check_clash_club_tun; then
    printf '%s\n' 'Clash Club 已安装，但 TUN 预检有异常。请在图形会话运行 bash install.sh --diagnose-clash-club。' >&2
  fi
}
