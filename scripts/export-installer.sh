# Called only after install.sh has verified the selected snapshot.
export_installer() (
  cd "$project_dir"
  local output=manjaro-app-bootstrap.run temp
  temp="$(mktemp "./.$output.XXXXXX")"
  trap 'if [[ -f $temp ]]; then unlink -- "$temp"; fi' EXIT
  cat > "$temp" <<'HEADER'
#!/usr/bin/env bash
set -Eeuo pipefail
payload="$(LC_ALL=C awk '/^__MANJARO_BUNDLE__$/ {print NR + 1; exit}' "$0")"
[[ -n $payload ]] || { echo '安装包不完整，请重新复制。' >&2; exit 1; }
work="$(mktemp -d -- "$HOME/.manjaro-bootstrap.XXXXXXXX")"
trap 'rm -r -- "$work"' EXIT
printf '正在解包到 %s，随后校验安装文件…\n' "$work"
tail -n "+$payload" -- "$0" | tar -xif - --no-same-owner -C "$work"
bash "$work/install.sh" "$@"
exit 0
__MANJARO_BUNDLE__
HEADER
  tar -cf - install.sh disabled-apps.txt README.md scripts/*.sh scripts/qq scripts/qq-show \
    scripts/wechat-show icons/*.png assets/SHA256SUMS "${bundle_files[@]/#/assets/}" >> "$temp"
  mv -fT -- "$temp" "$output"
  printf '请只在自己的设备间传递此文件（含个人配置）\n%s/%s\n' "$project_dir" "$output"
)
