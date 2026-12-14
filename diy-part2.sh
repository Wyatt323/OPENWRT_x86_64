#!/bin/bash
# Copyright (c) 2019-2020 P3TERX <https://p3terx.com>
# SPDX-License-Identifier: MIT
# Custom packages and defaults, run from the LEDE source root after installing feeds.

set -Eeuo pipefail
trap 'echo "::error file=diy-part2.sh,line=$LINENO::自定义配置失败，请检查上方日志"' ERR
export GIT_TERMINAL_PROMPT=0

test -f include/toplevel.mk
test -f feeds/luci/luci.mk

# 保留固定的 feeds，只移植 vlmcsd 的 APK 版本修复，并适配两个文件管理页面。
patch_dir="$(dirname "${BASH_SOURCE[0]}")/patches"
patch --batch --forward -p1 < "$patch_dir/apk/010-vlmcsd-version.patch"
patch --batch --forward -p1 < "$patch_dir/apk/020-luci-file-install.patch"

# gettext 0.22.5 的本地补丁不兼容新版 gnulib，只为此包固定兼容快照。
if [ -f package/libs/gettext-full/Makefile ] && \
   grep -Fxq 'PKG_VERSION:=0.22.5' package/libs/gettext-full/Makefile; then
    patch --batch --forward -p1 < "$patch_dir/lede/010-gettext-use-compatible-gnulib.patch"
fi

# LAN 地址和网关统一使用 files/etc/config/network 中的配置。
# 当前 LuCI 已使用 JS 状态页，无需修改旧 Lua 温度显示模板。
# 只取一次北京时间，跨天编译时镜像名、固件内版本和 GitHub 标签也保持一致。
release_tag=$(TZ=Asia/Shanghai date +%Y.%m.%d-%H%M)
image_date=${release_tag%-*}
mkdir -p files/usr/share/wyatt-ota
printf '%s\n' "$release_tag" > files/usr/share/wyatt-ota/version
chmod 0755 files/usr/libexec/rpcd/luci.wyatt-ota
sed -i "s/^IMG_PREFIX:=/IMG_PREFIX:=full-${image_date//./}-/" include/image.mk

# 统一连接跟踪上限，避免两条互相冲突的旧设置。
mkdir -p files/etc/sysctl.d
printf '%s\n' 'net.netfilter.nf_conntrack_max=165535' > files/etc/sysctl.d/99-custom-conntrack.conf
if [ -f files/etc/shadow ]; then
    chmod 0600 files/etc/shadow
fi

# 使用独立的 Argon 源，先移除 feed 安装的同名包链接。
./scripts/feeds uninstall luci-theme-argon
# 新版 Argon 已集成设置及翻译，旧插件会覆盖同名中文包并引入缺失依赖。
./scripts/feeds uninstall luci-app-argon-config
git clone https://github.com/jerrykuku/luci-theme-argon.git package/luci-theme-argon

# 本固件不使用 Open vSwitch；当前 feed 的同名 PROVIDES 会生成自依赖。
./scripts/feeds uninstall openvswitch ovn ovsd

# LuCI feed 的 EQoS 依赖高通 NSS；x86 使用已添加的 kenzok8 通用版本。
./scripts/feeds uninstall luci-app-eqos
./scripts/feeds install -p kenzok8 luci-app-eqos

# dnsmasq 的 IPset 子选项依赖 dnsmasq-full，不能再反向成为包本身的条件。
# 本固件供 OpenClash 使用，始终提供 IPset 内核模块。
sed -i 's/+PACKAGE_dnsmasq_full_ipset:kmod-ipt-ipset/+kmod-ipt-ipset/g' package/network/services/dnsmasq/Makefile

# 添加 MMWX 主题，首次启动默认启用。
git clone https://github.com/Wyatt323/luci-theme-mmwx.git package/luci-theme-mmwx
mkdir -p files/etc/uci-defaults
cp package/luci-theme-mmwx/examples/99-mmwx-default files/etc/uci-defaults/
chmod 0755 files/etc/uci-defaults/99-mmwx-default

# 下载实际启用的额外插件。未启用的插件可从 feeds 中另行选择。
mkdir -p package/lean
# luci-proto-minieap 已由 LuCI feed 提供，不重复拉取旧版本。
git clone --depth=1 https://github.com/BoringCat/luci-app-mentohust package/lean/luci-app-mentohust

# OpenClash 仅使用 vernesong 官方源码。VSSR 已停用。
./scripts/feeds uninstall luci-app-openclash
git clone --depth=1 https://github.com/vernesong/OpenClash package/lean/OpenClash

git clone --depth=1 https://github.com/esirplayground/luci-app-poweroff package/lean/luci-app-poweroff
# 原作者当前仓库同时提供测速界面、homebox 和 Ookla 依赖。
git clone --depth=1 https://github.com/sirpdboy/NetSpeedTest.git package/lean/NetSpeedTest
# 自带 speedtest 脚本不使用 pkg_resources；当前 Python feed 已移除此子包。
sed -i 's/ +python3-pkg-resources//g' package/lean/NetSpeedTest/luci-app-netspeedtest/Makefile
git clone --depth=1 https://github.com/nickilchen/luci-app-socat package/lean/luci-app-socat
