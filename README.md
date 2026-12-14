## 基于LEAN源码编译！
## 此固件默认不带Docker，需要Docker请自行fork，修改配置文件
  
**`apk-test` 是 APK 测试分支。** 在 Actions → Build OpenWrt_x86_64 → Run workflow 中选择 `apk-test`，两个验证选项均不勾选即可完整编译。成功后在本次运行的 Artifacts 下载 `OpenWrt_apk-test…`，保留 14 天。此分支不定时编译、不发布或清理 Releases，也不删除其他构建记录。

测试固件的在线更新仍只检查本仓库的正式 Release，不会检测 Actions 测试包。手动确认升级到正式版可能会切换回 `opkg`。测试前请备份配置，原来的 `.ipk` 不能作为 `.apk` 安装。
  
免配置，支持IPV6
  
LAN 管理地址为 **192.168.3.201**，网关和 DNS 为 `192.168.3.1`，以 `files/etc/config/network` 为准。
账号:root默认密码为：admin
请用Google Chrome浏览器来进入WEB管理界面，其他浏览器可能不兼容！！！

## 固件在线更新

**首次使用**：旧固件没有此菜单。请先备份配置，再从 [本仓库的 Releases](https://github.com/Wyatt323/OPENWRT_x86_64/releases) 手动刷入包含此功能的版本。以后在 LuCI 中进入 **系统 → 固件在线更新**：

1. 点击 **检查更新**，由路由器访问 `Wyatt323/OPENWRT_x86_64` 的最新正式 Release。只有标签比本机版本新时才提供下载，不自动刷写或降级。
2. 点击 **下载并校验**。UEFI 使用 `squashfs-combined-efi.img.gz`，传统 BIOS 使用 `squashfs-combined.img.gz`。不会选取 VMDK、单独的内核或 rootfs。固件暂存于路由器，需有足够的临时空间和内存，并预留 64 MiB。
3. 文件大小、GitHub 提供的 SHA-256 和 `sysupgrade -T` 均通过后，点击 **刷写固件**，确认版本和保留配置选项，再点击 **确认升级并重启**。默认保留配置，不保留自行安装的软件包；不保留配置时管理地址重置为 `192.168.3.201`。也可以删除已下载的固件，不执行升级。

升级前请另行备份重要数据，尤其是改过分区的系统盘。刷写期间不要断电。若检查或下载失败，请检查路由器的 DNS、系统时间、GitHub 连通性和 API 限额；校验失败不会强制刷写。

构建时以同一个北京时间生成固件版本文件 `/usr/share/wyatt-ota/version`（`YYYY.MM.DD-HHMM`）和镜像日期。在线更新使用 GitHub 的 `releases/latest` API，与下方用于触发构建的 `Update Checker` 无关。若自行修改仓库名、标签或文件名格式，需同步调整更新程序和工作流。

## 当前主题与插件

- 默认使用 [MMWX 主题](https://github.com/Wyatt323/luci-theme-mmwx)，同时内置 Argon。
- OpenClash 仅从 [vernesong/OpenClash](https://github.com/vernesong/OpenClash) 官方仓库拉取。
- VSSR 已停用，移除了失效的 VSSR 与 OpenClash 副本下载命令。
- 网速测试改用原作者 [sirpdboy/NetSpeedTest](https://github.com/sirpdboy/NetSpeedTest)，包括其配套依赖。
- EQoS 使用 kenzok8 软件源的通用版本，避开 LuCI 源中仅适用于高通 NSS 的依赖。清理当前源无法选中的 MTWiFi 和旧 PPTP 服务端界面选项；SQM 继续保留。
- 对当前 LEDE 的 dnsmasq IPset 循环依赖和网速测试的过期 Python 依赖做兼容处理；不安装本配置未使用、会生成自依赖的 Open vSwitch feed 包。
- packages 固定为 `bdb45ca0f4b1cb38605098021012967425dcf95d`，LuCI 25.12 固定为 `e881fed794a36dd18f282a4e227b7a1ced5679e5`。这两个提交保留 LEDE 必需的 PCI 数据库和 LuCI 网络模块，避开 2026-11-17 上游将它们移至 QWRT 核心后产生的依赖缺失。
- 启用 `apk-openssl`，禁用 `opkg`。移植 [上游版本修复](https://github.com/coolsnowwolf/packages/commit/7c330ad56fadd111af921c8db9a4833035ec02c5) 中的 `vlmcsd` 部分，仅把 APK 包版本改为 `0_svn1113-r5`，不改源码版本。
- 文件传输与高级设置的文件管理器改为安装 `.apk`，共用 LuCI 软件包管理器，不跳过签名和依赖检查。kenzok8 固定在 `5c1e294f3feb5822ca96089ecdfaa901fc5d59de` 以匹配补丁。显式包含 `mentohust` 后端。

## 验证与排查

- 手动运行时勾选 `config_only`，只检查 feeds、额外软件包和 `make defconfig` 后的最终配置，不执行固件下载、编译或发布。
- 只勾选 `gettext_only` 时，会下载依赖并实际编译 gettext 主机工具，检查安装后的 `msgfmt` 能否运行，不生成或发布固件。与 `config_only` 同时勾选时，只执行配置检查。
- 正常编译时保持 `config_only` 和 `gettext_only` 均不勾选。固件编译前先验证 gettext 主机工具，再构建交叉工具链，并实际编译、链接一个 C 程序。下载阶段首次最多 35 分钟，失败后降低并发重试，最多再运行 25 分钟；校验由构建系统负责，不按文件大小删除下载内容。
- 只缓存源码下载文件，不恢复编译产物或使用会修改 Makefile、跳过工具链的缓存插件，避免单包验证产生的不完整缓存影响固件构建。
- 下载或编译失败时，可以在该任务的 Artifacts 中下载 `build-logs`，查看 `download.log`、`tools.log`、`gettext-host.log`、`toolchain.log`、`toolchain-check.log`、`build.log`、最终配置和源码提交版本。`gettext-config` 目录保留 gettext 的配置日志、宏和生成的头文件。
- `make defconfig` 后检查包管理器、显式选择的 LuCI 应用、主题、协议、模块和关键依赖；缺失时直接停止构建。诊断日志记录所有 feeds 的实际提交版本。
- Kconfig 循环依赖按错误处理，同时检查配置日志，避免只凭 Actions 的绿色状态误判配置有效。
- 软件包全部准备好后才加载仓库配置，并用原始配置核对最终结果，避免 feeds 自动生成配置时丢失新加入的主题和插件。
- 编译后核对 `.manifest` 中的包管理器、`vlmcsd` 版本、`mentohust` 和最终配置选中的 LuCI 组件，并检查 BIOS 和 UEFI 两种 SquashFS 整盘压缩镜像。全部通过后才上传测试固件。
- `Update Checker` 保持手动触发，用于检查 LEDE 上游版本并按需触发主工作流；不再需要单独的 `ACTIONS_TRIGGER_PAT`。每周定时编译仅由 `main` 分支负责。

# 更新日志
## 2023年6月5日
由于之前上游代码的改动，变成了5.15内核，今天起重新编译6.1内核
## 2023年4月14日
### 加入design主题
![](https://img.imgdd.com/f210f3.dac3be67-fb91-42a3-943a-ee088685249f.png)
![](https://img.imgdd.com/f210f3.51b93cd8-5b4c-4377-9f8d-d928a30cf1b9.png)
  
## 2022年11月11日
### 由于高大全版本编译时间过长，导致编译失败，所以请在X86_full中自行选择需要的插件进行编译
