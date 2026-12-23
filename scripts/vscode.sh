# Vibrancy embeds the source computer's absolute file URL in VS Code's main.js.
# Resolve the runtime relative to main.js after moving the application to /opt.
vscode_out=resources/app/out
vibrancy_extension=illixion.vscode-vibrancy-continued

vibrancy_runtime() {
  local runtime
  runtime="$(sed -nE 's@.*import\("(file:///usr/share/code/resources/app/out/|\./)(vscode-vibrancy-runtime-v[0-9]+/index\.cjs)"\).*@\2@p' "$1")"
  [[ $runtime =~ ^vscode-vibrancy-runtime-v[0-9]+/index\.cjs$ ]] ||
    die '未找到可迁移的 Vibrancy 加载路径，请在源电脑启用 Vibrancy Continued 后重新打包。'
  printf '%s\n' "$runtime"
}

check_vscode_transparency_source() {
  local out="$1/$vscode_out" runtime
  runtime="$(vibrancy_runtime "$out/main.js")"
  [[ -s $out/$runtime ]] || die "缺少 Vibrancy 运行时：$out/$runtime"
  [[ -s $HOME/.config/Code/User/settings.json ]] || die '缺少 VS Code 用户设置。'
  local manifest
  for manifest in "$HOME/.vscode/extensions/$vibrancy_extension-"*/package.json; do
    if [[ -s $manifest ]]; then return 0; fi
  done
  die '源电脑缺少 Vibrancy Continued 扩展。'
}

check_vscode_transparency_bundle() {
  local app="$1" config="$2" runtime
  runtime="$(tar -xOzf "$app" "./$vscode_out/main.js" | vibrancy_runtime -)"
  tar -tzf "$app" "./$vscode_out/$runtime" >/dev/null ||
    die 'VS Code 快照缺少对应的 Vibrancy 运行时。'
  tar -tzf "$config" --wildcards --no-wildcards-match-slash \
    '.config/Code/User/settings.json' ".vscode/extensions/$vibrancy_extension-*/package.json" >/dev/null ||
    die '配置快照缺少 VS Code 用户设置或 Vibrancy Continued 扩展。'
  printf 'VS Code 透明效果检查通过（%s）。\n' "$runtime"
}

repair_vscode_transparency() {
  local out="$install_root/vscode/$vscode_out" runtime main
  main="$out/main.js"
  [[ -f $main && ! -L $main ]] || die "未找到项目安装的 VS Code：$main"
  runtime="$(vibrancy_runtime "$main")"
  [[ -s $out/$runtime ]] || die "缺少 Vibrancy 运行时：$out/$runtime"
  if grep -Fq "import(\"./$runtime\")" "$main"; then
    printf 'VS Code 已使用随程序安装的 Vibrancy 运行时。\n'
    return 0
  fi
  mkdir -p "$backup_dir/vscode"
  cp -- "$main" "$backup_dir/vscode/main.js"
  sudo sed -i -E 's@import\("file:///usr/share/code/resources/app/out/(vscode-vibrancy-runtime-v[0-9]+/index\.cjs)"\)@import("./\1")@' "$main"
  grep -Fq "import(\"./$runtime\")" "$main" || die '更新 VS Code 透明运行时路径失败。'
  printf '已修复 VS Code 透明效果加载路径。备份位于 %s/vscode/main.js\n' "$backup_dir"
}
