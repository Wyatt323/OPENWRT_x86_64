# OpenWrt x86_64 · Minimalist

本分支从 main 独立维护，使用 LEDE、opkg 和 SquashFS。**唯一主题是 [MMWX](https://github.com/Wyatt323/luci-theme-mmwx)**。保留原来的网卡驱动、IPv4/IPv6、PPPoE、DNS/DHCP、防火墙、SSH、LuCI 状态/网络/系统和固件在线更新。保留 800 MiB 系统分区，为后装应用留空间。

## 按需安装

- LuCI → **iStore**：从 [LinkEase 官方应用商店](https://github.com/linkease/istore) 挑选应用。保留 **系统 → 软件包**，也可以安装匹配的 IPK。
- 仅预装三个 LuCI 应用包：防火墙、软件包管理器和 iStore。OpenClash、AdGuard Home、测速、多拨、流控、DDNS、UPnP、Docker 等不预装。
- 商店并不提供所有插件。请核对架构、依赖和空间，内核模块必须匹配本机内核 ABI；不要强制安装或混用 APK。LEDE 与原版 OpenWrt 的软件源并不完全兼容。

## 编译和首次安装

1. 在 GitHub Actions 的 **Build OpenWrt_x86_64 → Run workflow** 选择 **Minimalist**。工作流沿用主分支的文件名以便从默认分支发起。推送到本分支或勾选 config_only 时只验证配置；手动运行且不勾选测试项才会编译并发布。没有定时编译。
2. 查看 [Releases](https://github.com/Wyatt323/OPENWRT_x86_64/releases) 的 **Minimalist** 预发布。备份配置及重要数据后，按启动方式选取 minimalist- 开头的整盘镜像：UEFI 用 squashfs-combined-efi.img.gz，传统 BIOS 用 squashfs-combined.img.gz。首次从其他版本切换需手动刷入，不建议恢复旧版的主题配置。
3. 延续仓库的旁路由网络配置：LAN 为 192.168.3.201，网关和 DNS 为 192.168.3.1。首次登录后立即修改 root 密码。避免与现有设备地址冲突。

## 极简版在线更新

进入 **系统 → 固件在线更新**。仅从本仓库最近 50 条发布中选取版本最高的 minimalist-YYYY.MM.DD-HHMM 预发布，匹配 BIOS/UEFI，不回退到完整版。此分支不占用主线 Latest，也不清理其他分支的发布。

下载后验证大小、SHA-256 和 sysupgrade -T；确认才会刷写并重启。升级前请另行备份，保留配置不等于保留后装应用。请记录需要重新安装的插件。

## 维护

- x86_64-minimalist.config 控制软件包，diy-part1.sh 固定基础源和 iStore，diy-part2.sh 设置主题与镜像前缀。
- scripts/check-config.sh 同时检查最终配置和构建产物清单。增减 LuCI 应用或主题时需同步调整允许列表。
- scripts/test-ota.sh 为离线模拟测试，需 Bash、jq、flock、sha256sum、OpenWrt jsonfilter 和 jshn；不调用真实刷机程序。
