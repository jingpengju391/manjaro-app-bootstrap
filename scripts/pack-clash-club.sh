#!/usr/bin/env bash
set -Eeuo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$project_dir/scripts/apps.sh"
source "$project_dir/scripts/clash-club.sh"
load_selection
if [[ "${1:-}" == --enable && $# -eq 2 && "$2" == clash-club ]]; then
  set_selection 0 clash-club
elif (( $# )); then
  die 'Usage: bash scripts/pack-clash-club.sh [--enable clash-club]'
fi
enabled clash-club || die 'clash-club 已禁用，添加 --enable clash-club 可临时打包。'

source_dir="$(cd -- "${CLASH_CLUB_PROJECT:-$HOME/Documents/workspaces/clash-club-nsh}" && pwd)"
assets="$project_dir/assets"
mkdir -p "$assets"
staging="$(mktemp -d -- "$assets/.clash-club-XXXXXX")"
trap 'rm -rf -- "$staging"' EXIT

# Only consider this build's output, regardless of pkgver, pkgrel or old builds.
( cd "$source_dir" && NSH_DIST_DIR="$staging" node scripts/package-arch.mjs )
shopt -s nullglob
packages=("$staging"/clash-club-*.pkg.tar.zst)
(( ${#packages[@]} == 1 )) || die "本次构建应生成一个 Clash Club 原生包，实际找到 ${#packages[@]} 个。"
package="${packages[0]}"
[[ -f $package && ! -L $package ]] || die "安装包不是普通文件：$package"
check_clash_club_package "$package"

# Reject packages that rewrote the pinned Concord payload (e.g. makepkg stripping).
for file in concord libconcord_tsnet.so; do
  expected="$(sha256sum < "$staging/Clash Club/resources/sidecar/$file")"
  actual="$(bsdtar -xOf "$package" "usr/lib/clash-club/resources/sidecar/$file" | sha256sum)"
  [[ $expected == "$actual" ]] || die "Clash Club 原生包改变了 $file，请检查 PKGBUILD 的 strip 选项。"
done

mv -T -- "$package" "$staging/$clash_club_package"
{
  if [[ -f "$assets/SHA256SUMS" ]]; then
    # Leave every other application and its checksum untouched.
    awk -v pkg="$clash_club_package" '$2 != pkg && $2 != "clash-club.tar.gz"' "$assets/SHA256SUMS"
  fi
  (cd "$staging" && sha256sum "$clash_club_package")
} > "$staging/SHA256SUMS"
mv -fT -- "$staging/$clash_club_package" "$assets/$clash_club_package"
mv -fT -- "$staging/SHA256SUMS" "$assets/SHA256SUMS"
printf '已更新迁移包：%s → %s\n' "${package##*/}" "$assets/$clash_club_package"
