# Manjaro 十项软件一键迁移

将整个项目复制到目标电脑，以普通桌面用户运行：

```bash
国内可以尝试这个源下载：
sudo pacman-mirrors --api --url https://mirror.freedif.org/Manjaro/

bash install.sh
```

支持 x86_64 Manjaro stable/testing/unstable。安装时联网完整升级系统并安装输入法和依赖，需要 sudo 密码。九个应用已打包，无需重新 clone 或编译。

| 软件 | 来源 |
| --- | --- |
| Fcitx5 中文/Rime | 目标机官方仓库，恢复本机输入法配置和词库 |
| Google Chrome | 本机 /opt/google/chrome |
| Clash Party | 本机 /opt/Clash Party 已构建程序 |
| Clash Club | 本机 Clash Club 3.8.1 原生 Linux 构建程序 |
| VS Code | 本机 /usr/share/code |
| Typora | 本机 ~/Applications/typora |
| Termius 中文修改版 | 本机 ~/.local/opt/termius-zh，排除 .bak 备份 |
| ChatGPT | 本机 /opt/chatgpt 已安装版本 |
| 微信 | 本机 ~/Applications/WeChatLinux_x86_64.AppImage，实际文件随项目携带 |
| QQ | 本机 ~/Applications/QQ.AppImage，实际文件随项目携带 |

已有其他软件的电脑可以单独安装或更新微信和 QQ。

```bash
bash install.sh --wechat-only
bash install.sh --qq-only
```

从 GitHub 克隆后，完整迁移需要复制源电脑上已打包的 `assets/`，或在源电脑运行 `bash scripts/pack-local.sh` 生成快照。

只补装 QQ 时，可下载 3.2.36 的 x86_64 AppImage，保存为 `assets/QQ.AppImage`，再执行 `bash install.sh --qq-only`。安装器会先校验 SHA-256。[腾讯下载](https://qqdl.gtimg.cn/qqfile/QQNTV2/9.9.38/release/94678ac2/QQ_3.2.36_261202_x86_64_01.AppImage) · [同一文件的镜像](https://github.com/a1515333102/QQ-Releases/releases/download/9.9.38%2B3.2.36/QQ_3.2.36_261202_x86_64_01.AppImage)

微信安装至 `~/Applications/WeChatLinux_x86_64.AppImage`，生成微信菜单入口和 `wechat` 命令，启动时设置 Fcitx 输入法环境。QQ 保留 `~/Applications/QQ.AppImage`，从解包后的 `~/Applications/QQ/` 启动，生成 QQ 菜单入口和 `qq` 命令。两项补装流程在缺少依赖时会联网安装依赖，不会迁移登录状态和聊天记录。

安装时会一并部署 `~/.local/bin/wechat-show` 和 `~/.local/bin/qq-show`。在 Xfce/X11 上，先安装应用及这两个脚本，再用 `manjaro-shortcut-kit` 导入 `Ctrl+Alt+W` 和 `Ctrl+Alt+Q`。应用在前台时按对应快捷键会收回托盘，在后台时会唤回原窗口，应用未运行时会启动。

程序安装至 `/opt/manjaro-app-bootstrap/`，生成用户菜单入口和 `~/.local/bin` 命令。不登记为 pacman 包，可能与目标机原有菜单入口同时存在。快照更新需要在源电脑重新打包再迁移。ChatGPT 沿用本机版本，未确认其发行来源。Clash Club 的 Concord 内核会设置 `cap_net_admin,cap_net_raw` 能力，以便使用 TUN。

迁移 Fcitx5 配置/词库、VS Code 设置/快捷键/代码片段/扩展、Typora 用户设置/主题。绝对路径及扩展依赖的外部工具可能需要调整。Chrome、Termius、ChatGPT 和 Clash Club 需在目标机重新确认登录或订阅；不打包账号数据库、SSH 私钥、浏览器用户资料、Clash Party 配置/订阅或 Clash Club 配置/订阅。修改版功能和新系统兼容性需要实际启动验证。

安装前关闭相关软件。被覆盖的用户文件保存在 `~/.local/share/manjaro-app-bootstrap/backups/时间戳/`，已有的项目程序目录重命名为 `.backup-时间戳`，可以手动恢复。不会删除目标机原有 Clash Party 订阅。

只校验项目完整性、压缩包和程序入口，不执行安装：

```bash
bash install.sh --check
```

在源电脑刷新快照（替换项目内的现有快照）：

```bash
bash scripts/pack-local.sh
```

`assets/manifest.txt` 记录快照时间和已知版本，`assets/SHA256SUMS` 用于损坏检测。应用程序使用原有构建结果，不依赖源码目录。个人设置中可能含有路径或令牌，请只在自己的设备之间传递快照。

旧微信符号链接已替换为实际文件，可复制到 exFAT U 盘。Clash Verge 不在安装范围内。校验通过不代表已完成新机器上的实装和图形界面测试。
