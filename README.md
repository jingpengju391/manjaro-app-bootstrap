# Manjaro 十项软件迁移与安装

### 首次迁移

**仅克隆或拉取 Git 仓库无法完整安装。** Git 中的 `assets/` 只有校验清单。请在存有应用快照的源电脑进入项目目录，以普通用户运行：

```bash
国内可以尝试这个源下载：
sudo pacman-mirrors --api --url https://mirror.freedif.org/Manjaro/

bash install.sh --export
```

把项目根目录生成的 **`manjaro-app-bootstrap.run`** 复制到目标机。它含脚本、图标、已启用的应用快照和个人配置，请勿公开上传。目标机无需克隆仓库。关闭待迁移的应用，进入文件所在目录，以普通桌面用户运行：

```bash
bash manjaro-app-bootstrap.run
```

安装器在用户主目录临时解包并自动校验，退出时清理临时目录。只验证可运行 `bash manjaro-app-bootstrap.run --check`。若已复制整个项目（含完整的 `assets/`），仍可使用 `bash install.sh`。仅修复以前迁移过的 VS Code 透明效果，直接在项目目录运行 `bash install.sh --repair-vscode-transparency`，无需安装包。

支持 x86_64 Manjaro stable/testing/unstable。安装时联网完整升级系统并安装输入法和依赖，需要 sudo 密码。Clash Party 默认禁用，安装器只处理已启用的软件。

| 软件 ID | 软件 | 来源 |
| --- | --- | --- |
| `fcitx5` | Fcitx5 中文/Rime | 目标机官方仓库，恢复本机输入法配置和词库 |
| `chrome` | Google Chrome | 本机 /opt/google/chrome |
| `clash-party` | Clash Party | 本机 /opt/Clash Party 已构建程序 |
| `clash-club` | Clash Club | `assets/clash-club.pkg.tar.zst` 原生 pacman 包 |
| `vscode` | VS Code | 本机 /usr/share/code |
| `typora` | Typora | 本机 ~/Applications/typora |
| `termius` | Termius 中文修改版 | 本机 ~/.local/opt/termius-zh，排除 .bak 备份 |
| `chatgpt` | ChatGPT | 本机 /opt/chatgpt 已安装版本 |
| `wechat` | 微信 | 本机 ~/Applications/WeChatLinux_x86_64.AppImage，实际文件随项目携带 |
| `qq` | QQ | 本机 ~/Applications/QQ.AppImage，实际文件随项目携带 |

### 选择安装哪些软件

查看当前启用状态：

```bash
bash install.sh --list
```

长期禁用某项，在项目根目录的 `disabled-apps.txt` 中添加其软件 ID，每行一个。默认已包含 `clash-party`。删除对应行可恢复。禁用会跳过该应用的打包或安装，不会卸载目标机已有软件或清除其配置。

也可用命令行临时调整本次安装，多个 ID 用逗号分隔：

```bash
bash install.sh --disable clash-party,typora
bash install.sh --enable clash-party
```

重新打包快照时也可调整长期禁用列表：

```bash
bash scripts/pack-local.sh --disable clash-party
bash scripts/pack-local.sh --enable clash-party
```

已有其他软件的电脑可以单独安装或更新微信和 QQ。

```bash
bash install.sh --wechat-only
bash install.sh --qq-only
```

从 GitHub 克隆后，完整迁移需要复制源电脑上已打包的 `assets/`，或在源电脑运行 `bash scripts/pack-local.sh` 生成快照。

只补装 QQ 时，可下载 3.2.36 的 x86_64 AppImage，保存为 `assets/QQ.AppImage`，再执行 `bash install.sh --qq-only`。安装器会先校验 SHA-256。[腾讯下载](https://qqdl.gtimg.cn/qqfile/QQNTV2/9.9.38/release/94678ac2/QQ_3.2.36_261202_x86_64_01.AppImage) · [同一文件的镜像](https://github.com/a1515333102/QQ-Releases/releases/download/9.9.38%2B3.2.36/QQ_3.2.36_261202_x86_64_01.AppImage)

微信安装至 `~/Applications/WeChatLinux_x86_64.AppImage`，生成微信菜单入口和 `wechat` 命令，启动时设置 Fcitx 输入法环境。QQ 保留 `~/Applications/QQ.AppImage`，从解包后的 `~/Applications/QQ/` 启动，生成 QQ 菜单入口和 `qq` 命令。两项补装流程在缺少依赖时会联网安装依赖，不会迁移登录状态和聊天记录。

安装时会一并部署 `~/.local/bin/wechat-show` 和 `~/.local/bin/qq-show`。在 Xfce/X11 上，先安装应用及这两个脚本，再用 `manjaro-shortcut-kit` 导入 `Ctrl+Alt+W` 和 `Ctrl+Alt+Q`。应用在前台时按对应快捷键会收回托盘，在后台时会唤回原窗口，应用未运行时会启动。

大部分程序安装至 `/opt/manjaro-app-bootstrap/`，并生成用户菜单入口和 `~/.local/bin` 命令。这些程序不登记为 pacman 包。菜单入口复用应用的标准 desktop 文件名，以用户入口覆盖同 ID 的系统菜单项，避免重复显示。快照更新需要在源电脑重新打包再迁移。ChatGPT 沿用本机版本，未确认其发行来源。

### VS Code 透明效果

默认安装会迁移本机的 Vibrancy Continued 扩展、用户配色和透明补丁。当前快照使用 Pale Fire 主题，编辑器背景为 `#1e1e1ecc`（80% 不透明）。安装器将补丁中指向 `/usr/share/code` 的运行时路径改为相对路径，让迁移后的 VS Code 从自身目录加载透明组件。打包前请确保源电脑已经启用 Vibrancy Continued。

如果目标机已经用旧版脚本安装过本项目的 VS Code，完全退出 VS Code 后，在新版项目目录运行以下命令，再从应用菜单打开 VS Code。

```bash
bash install.sh --repair-vscode-transparency
```

单独修复只备份并更新 `/opt/manjaro-app-bootstrap/vscode` 下的加载路径，保留用户设置，无需重新复制安装包。若窗口仍不透明，请检查目标机是否启用了桌面合成。

### Clash Club 更新和虚拟网卡（TUN）

旧版迁移脚本把 Clash Club 解压到 `/opt/manjaro-app-bootstrap/clash-club`，只对该副本的 Concord 做一次 `setcap`。对应的原生包提供 `clash-helper.service` 和 pacman 钩子，负责在安装或升级后给 `/usr/lib/clash-club/resources/sidecar/concord` 设置 `cap_net_admin,cap_net_raw`。新版迁移脚本用 pacman 安装该包，检查权限是否实际生效，并备份仍指向旧 `/opt` 路径的项目菜单入口和命令。用户配置和订阅保留。

关闭 Clash Club，包括托盘中的旧进程，再在目标电脑更新。以下命令只安装或更新 Clash Club 及其缺少的依赖。

```bash
bash install.sh --clash-club-only
```

重新从菜单打开 Clash Club，再测试虚拟网卡。如果仍开不了，在同一桌面会话运行下面两条命令，并查看 Clash Club 的内核日志。

```bash
bash install.sh --diagnose-clash-club
journalctl -u clash-helper.service -b --no-pager
```

在故障电脑上点一次虚拟网卡开关，保留 Clash Club 运行，再执行诊断。诊断会显示实际启动的应用和 Concord 路径、内核进程的有效权限，以及最近的 TUN 日志摘要。诊断不会创建网卡或改动路由。在容器、受限会话、带 `nosuid` 的挂载点，或者自定义了 `CLASH_CLUB_RESOURCES` 时，仍可能需要检查实际运行环境。

若 Concord 的网络权限已生效，但 `/dev/net/tun` 不可用，检查目标机的 Linux TUN 设备。普通 Manjaro 主机可执行 `sudo modprobe tun`，再用 `ls -l /dev/net/tun` 确认字符设备出现。若刚升级内核并且当前内核的模块目录已经不存在，请先重启。安装器在缺少 TUN 设备且内核尚未注册它时也会尝试加载模块。不会修改设备权限或添加开机设置。

只从源码目录重新构建并更新迁移项目里的 Clash Club 包，不会重打包其他软件。

```bash
bash scripts/pack-clash-club.sh && bash install.sh --clash-club-only --check
```

要同时导出完整安装器，用 `&&` 让导出只在打包成功后运行。单独运行 `--export` 会使用现有快照。

```bash
bash scripts/pack-clash-club.sh && bash install.sh --export
```

源码目录默认是 `~/Documents/workspaces/clash-club-nsh`，可用 `CLASH_CLUB_PROJECT` 指定。需要源码项目已准备好的原生资源和构建工具。脚本通过 `NSH_DIST_DIR` 将本次构建输出到独立临时目录，自动识别并校验唯一的原生包。版本号和发行号变化时无需改脚本，源码目录中已有的 `dist/native` 产物保持不变。

打包成功后会更新 `assets/clash-club.pkg.tar.zst` 和 `assets/SHA256SUMS`。Git 只跟踪校验清单。手动迁移时请一并复制安装包和清单。

迁移 Fcitx5 配置/词库、VS Code 设置/快捷键/代码片段/扩展、Typora 用户设置/主题。绝对路径及扩展依赖的外部工具可能需要调整。Chrome、Termius、ChatGPT 和 Clash Club 需在目标机重新确认登录或订阅；不打包账号数据库、SSH 私钥、浏览器用户资料、Clash Party 配置/订阅或 Clash Club 配置/订阅。修改版功能和新系统兼容性需要实际启动验证。

安装前关闭相关软件。被覆盖的用户文件保存在 `~/.local/share/manjaro-app-bootstrap/backups/时间戳/`，已有的项目程序目录重命名为 `.backup-时间戳`，可以手动恢复。不会删除目标机原有 Clash Party 订阅。

若应用已经安装但菜单图标或入口异常，可只重建当前机器已有应用的菜单入口：

```bash
bash install.sh --repair-menu
```

安装器为 Chrome、Clash Party 和微信携带图标，并复制到用户图标目录，不依赖迁移 U 盘或项目目录长期挂载。其他应用使用应用包内图标或 QQ AppImage 解包图标。菜单入口通过 `desktop-file-validate` 校验，图标通过 GdkPixbuf 检查。具体显示还可能受桌面菜单缓存、图标主题和应用窗口自身图标影响。安装入口进入“所有应用程序”列表，Xfce 收藏夹仍由桌面环境单独管理。若列表未及时刷新，请注销再登录。

只校验已启用项目的文件、SHA-256、程序入口和图标，不执行安装：

```bash
bash install.sh --check
```

在源电脑刷新快照（替换项目内的现有快照）：

```bash
bash scripts/pack-local.sh
```

`assets/manifest.txt` 记录快照时间、启用的软件和来源路径，`assets/SHA256SUMS` 用于损坏检测。应用程序使用原有构建结果，不依赖源码目录。个人设置中可能含有路径或令牌，请只在自己的设备之间传递快照。

旧微信符号链接已替换为实际文件，可复制到 exFAT U 盘。Clash Verge 不在安装范围内。校验通过不代表已完成新机器上的实装和图形界面测试。
